import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';

import '../../../../app/theme/app_colors.dart';
import '../../../../core/config/features.dart';
import '../../../../core/di/injection.dart';
import '../../../../shared/support/support_links.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../domain/entities/message.dart';
import '../bloc/conversation_cubit.dart';
import '../bloc/unread_cubit.dart';
import '../chat_dates.dart';
import '../widgets/chat_widgets.dart';

/// Discussion avec Allô Kickas (le service client), sur le modèle de WhatsApp : fond beige, bulles avec pointe,
/// heure et ✓✓ dans la bulle, séparateurs de date, « N messages non lus », date flottante au
/// défilement, bouton « descendre », photos, réponses citées et menu d'actions (appui long).
class MessagesPage extends StatelessWidget {
  const MessagesPage({super.key});

  @override
  Widget build(BuildContext context) {
    return BlocProvider(
      create: (_) => ConversationCubit(sl())..start(),
      child: BlocListener<ConversationCubit, ConversationState>(
        // Ouvrir la discussion la marque lue côté serveur.
        listenWhen: (a, b) => b.status.isSuccess && a.conversation != b.conversation,
        listener: (context, _) => context.read<UnreadCubit>().markAllRead(),
        child: const _MessagesView(),
      ),
    );
  }
}

/// Élément de la liste : avis, date, « non lus » ou message.
sealed class _Entry {
  const _Entry();
}

class _NoticeEntry extends _Entry {
  const _NoticeEntry();
}

class _DayEntry extends _Entry {
  const _DayEntry(this.day);
  final DateTime day;
}

class _UnreadEntry extends _Entry {
  const _UnreadEntry(this.count);
  final int count;
}

class _MessageEntry extends _Entry {
  const _MessageEntry(this.message, {required this.first});
  final Message message;
  final bool first;
}

enum _Action { reply, whatsapp, copy, forward, pin, star, report, delete }

class _MessagesView extends StatefulWidget {
  const _MessagesView();

  @override
  State<_MessagesView> createState() => _MessagesViewState();
}

class _MessagesViewState extends State<_MessagesView> {
  final _input = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  final _listKey = GlobalKey();
  final _keys = <String, GlobalKey>{};
  String? _flash;
  String? _selected;
  bool _starredOnly = false;
  int _pinIndex = 0;

  // « N messages non lus » : figé à la première ouverture.
  bool _unreadFrozen = false;
  String? _unreadAnchor;
  int _unreadCount = 0;

  // Date flottante et bouton « descendre ».
  String? _floatingDay;
  Timer? _floatingTimer;
  bool _showDown = false;
  int _newWhileAway = 0;
  int _lastCount = 0;

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void dispose() {
    // _input.dispose();
    _floatingTimer?.cancel();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  // --- liste -----------------------------------------------------------------

  List<_Entry> _entries(List<Message> messages) {
    final out = <_Entry>[const _NoticeEntry()];
    Message? prev;
    for (final m in messages) {
      final newDay = m.createdAt != null && !ChatDates.sameDay(prev?.createdAt, m.createdAt);
      if (newDay) out.add(_DayEntry(m.createdAt!));
      final unread = m.id == _unreadAnchor && !_starredOnly;
      if (unread) out.add(_UnreadEntry(_unreadCount));
      final first = prev == null || newDay || unread || prev.fromClient != m.fromClient;
      out.add(_MessageEntry(m, first: first));
      prev = m;
    }
    return out;
  }

  void _freezeUnread(Conversation c) {
    if (_unreadFrozen) return;
    _unreadFrozen = true;
    final since = c.myPreviousReadAt;
    final unread = [
      for (final m in c.messages)
        if (!m.fromClient && m.createdAt != null && (since == null || m.createdAt!.isAfter(since))) m,
    ];
    if (unread.isEmpty) return;
    _unreadAnchor = unread.first.id;
    _unreadCount = unread.length;
    // Comme WhatsApp : la discussion s'ouvre sur le premier message non lu.
    WidgetsBinding.instance.addPostFrameCallback((_) => _reveal(_unreadAnchor!, flash: false));
  }

  void _onScroll() {
    if (!_scroll.hasClients) return;
    final away = _scroll.offset > 300;
    if (away != _showDown) setState(() => _showDown = away);
    if (!away && _newWhileAway > 0) setState(() => _newWhileAway = 0);
    _updateFloatingDay();
  }

  /// Date du message le plus haut visible, affichée en haut pendant le défilement.
  void _updateFloatingDay() {
    final listBox = _listKey.currentContext?.findRenderObject() as RenderBox?;
    if (listBox == null) return;
    final top = listBox.localToGlobal(Offset.zero).dy;
    DateTime? best;
    var bestY = double.infinity;
    for (final m in context.read<ConversationCubit>().state.messages) {
      final box = _keys[m.id]?.currentContext?.findRenderObject() as RenderBox?;
      if (box == null || !box.attached || m.createdAt == null) continue;
      final y = box.localToGlobal(Offset.zero).dy;
      if (y + box.size.height > top && y < bestY) {
        bestY = y;
        best = m.createdAt;
      }
    }
    if (best == null) return;
    final label = ChatDates.dayLabel(best);
    if (label != _floatingDay) setState(() => _floatingDay = label);
    _floatingTimer?.cancel();
    _floatingTimer = Timer(const Duration(milliseconds: 1400), () {
      if (mounted) setState(() => _floatingDay = null);
    });
  }

  void _toBottom() {
    if (!_scroll.hasClients) return;
    _scroll.animateTo(0, duration: const Duration(milliseconds: 300), curve: Curves.easeOut);
    setState(() => _newWhileAway = 0);
  }

  GlobalKey _keyFor(String id) => _keys.putIfAbsent(id, GlobalKey.new);

  /// Amène un message à l'écran (en remontant le fil si besoin), et le fait clignoter.
  Future<void> _reveal(String id, {bool flash = true}) async {
    for (var i = 0; i < 40 && _keys[id]?.currentContext == null; i++) {
      if (!_scroll.hasClients) return;
      final pos = _scroll.position;
      if (pos.pixels >= pos.maxScrollExtent) break;
      // Liste inversée : les messages plus anciens sont plus loin.
      await _scroll.animateTo(
        (pos.pixels + pos.viewportDimension * 0.8).clamp(0, pos.maxScrollExtent),
        duration: const Duration(milliseconds: 120),
        curve: Curves.linear,
      );
    }
    final ctx = _keys[id]?.currentContext;
    if (ctx == null || !ctx.mounted) return;
    await Scrollable.ensureVisible(ctx, alignment: flash ? 0.5 : 0.25, duration: const Duration(milliseconds: 250));
    if (!mounted || !flash) return;
    setState(() => _flash = id);
    await Future<void>.delayed(const Duration(milliseconds: 1400));
    if (mounted && _flash == id) setState(() => _flash = null);
  }

  Future<void> _jumpTo(String id) async {
    final exists = context.read<ConversationCubit>().state.messages.any((m) => m.id == id);
    if (!exists) {
      showSnack(context, 'Ce message n\'est plus disponible.');
      return;
    }
    if (_starredOnly) setState(() => _starredOnly = false);
    await _reveal(id);
  }

  // --- envoi -----------------------------------------------------------------

  Future<void> _send() async {
    final text = _input.text;
    if (text.trim().isEmpty) return;
    _input.clear();
    _toBottom();
    final ok = await context.read<ConversationCubit>().send(text);
    if (!ok && mounted) _input.text = text;
  }

  Future<void> _sendPhoto(ImageSource source) async {
    final cubit = context.read<ConversationCubit>();
    final file = await ImagePicker().pickImage(source: source, maxWidth: 1600, imageQuality: 85);
    if (file == null || !mounted) return;
    final caption = _input.text.trim();
    _input.clear();
    _toBottom();
    final ok = await cubit.sendPhoto(file.path, caption: caption.isEmpty ? null : caption);
    if (!ok && mounted) _input.text = caption;
  }

  void _reply(Message m) {
    if (m.pending || m.deleted) return;
    HapticFeedback.selectionClick();
    context.read<ConversationCubit>().replyTo(m);
    _focus.requestFocus();
  }

  // --- menu d'un message -----------------------------------------------------

  /// Menu d'un message (appui long), comme sur WhatsApp.
  Future<void> _actions(Message m) async {
    HapticFeedback.mediumImpact();
    final cubit = context.read<ConversationCubit>();
    final text = m.plainText;
    setState(() => _selected = m.id);
    final choice = await showModalBottomSheet<_Action>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (context) {
        Widget tile(_Action a, IconData icon, String label, {Color? color, bool enabled = true}) => ListTile(
          leading: Icon(icon, color: color),
          title: Text(label, style: TextStyle(color: color)),
          enabled: enabled,
          dense: true,
          onTap: () => Navigator.pop(context, a),
        );
        return SafeArea(
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: m.deleted
                  ? [tile(_Action.delete, Icons.delete_outline, 'Supprimer de mon écran', color: AppColors.danger)]
                  : [
                      tile(_Action.reply, Icons.reply, 'Répondre'),
                      tile(_Action.whatsapp, Icons.chat_outlined, 'Envoyer sur WhatsApp'),
                      if (text.isNotEmpty) tile(_Action.copy, Icons.copy_rounded, 'Copier'),
                      if (text.isNotEmpty && m.kind != MessageKind.offer && m.kind != MessageKind.invoice)
                        tile(_Action.forward, Icons.shortcut_rounded, 'Transférer'),
                      if (Features.messageMarks || m.pinned)
                        tile(
                          _Action.pin,
                          m.pinned ? Icons.push_pin : Icons.push_pin_outlined,
                          m.pinned ? 'Désépingler' : 'Épingler',
                        ),
                      if (Features.messageMarks || m.starred)
                        tile(
                          _Action.star,
                          m.starred ? Icons.star_rounded : Icons.star_outline_rounded,
                          m.starred ? 'Retirer des importants' : 'Marquer comme important',
                        ),
                      if (!m.fromClient)
                        tile(
                          _Action.report,
                          Icons.flag_outlined,
                          m.reported ? 'Signalé' : 'Signaler',
                          enabled: !m.reported,
                        ),
                      tile(_Action.delete, Icons.delete_outline, 'Supprimer', color: AppColors.danger),
                    ],
            ),
          ),
        );
      },
    );
    if (!mounted) return;
    setState(() => _selected = null);
    if (choice == null) return;
    switch (choice) {
      case _Action.reply:
        _reply(m);
      case _Action.whatsapp:
        await openExternal(
          context,
          supportWhatsApp(
            text.isEmpty
                ? 'Bonjour Kickas, à propos de notre discussion dans l\'application.'
                : 'Bonjour Kickas, à propos de ce message : « $text »',
          ),
        );
      case _Action.copy:
        await Clipboard.setData(ClipboardData(text: text));
        if (mounted) showSnack(context, 'Texte copié.');
      case _Action.forward:
        final size = MediaQuery.sizeOf(context);
        await SharePlus.instance.share(
          ShareParams(
            text: text,
            sharePositionOrigin: Rect.fromCenter(center: size.center(Offset.zero), width: 1, height: 1),
          ),
        );
      case _Action.pin:
        if (await cubit.togglePin(m) && mounted) {
          showSnack(context, m.pinned ? 'Message désépinglé.' : 'Message épinglé en haut de la discussion.');
        }
      case _Action.star:
        if (await cubit.toggleStar(m) && mounted) {
          showSnack(context, m.starred ? 'Retiré des messages importants.' : 'Ajouté aux messages importants.');
        }
      case _Action.report:
        final r = await showModalBottomSheet<(ReportReason, String)>(
          context: context,
          isScrollControlled: true,
          showDragHandle: true,
          builder: (_) => const ReportSheet(),
        );
        if (r != null && await cubit.report(m, r.$1, comment: r.$2) && mounted) {
          showSnack(context, 'Merci : le message a été signalé à l\'équipe Kickas.');
        }
      case _Action.delete:
        final forEveryone = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Supprimer le message ?'),
            content: Text(
              m.canDelete
                  ? '« Supprimer pour tous » le retire aussi chez le vendeur (il verra « Message supprimé »).'
                  : 'Il disparaîtra seulement de votre écran.',
            ),
            actionsOverflowDirection: VerticalDirection.down,
            actionsOverflowButtonSpacing: 4,
            actions: [
              TextButton(onPressed: () => Navigator.pop(context), child: const Text('Annuler')),
              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Supprimer pour moi')),
              if (m.canDelete)
                TextButton(
                  style: TextButton.styleFrom(foregroundColor: AppColors.danger),
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Supprimer pour tous'),
                ),
            ],
          ),
        );
        if (forEveryone != null && await cubit.delete(m, forEveryone: forEveryone) && mounted) {
          showSnack(context, forEveryone ? 'Message supprimé pour tous.' : 'Message supprimé de votre écran.');
        }
    }
  }

  // --- écran -----------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            CircleAvatar(
              radius: 19,
              backgroundColor: AppColors.orange,
              child: Icon(Icons.storefront_rounded, color: Colors.white, size: 21),
            ),
            SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Allô Kickas', maxLines: 1, overflow: TextOverflow.ellipsis),
                  Text(
                    'Experts pièces auto · répond en général dans l\'heure',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12, color: AppColors.muted, fontWeight: FontWeight.w500),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          BlocBuilder<ConversationCubit, ConversationState>(
            buildWhen: (a, b) => a.messages != b.messages,
            builder: (context, state) {
              final n = state.messages.where((m) => m.starred).length;
              if (n == 0 && !_starredOnly) return const SizedBox.shrink();
              return IconButton(
                tooltip: _starredOnly ? 'Afficher tous les messages' : 'Messages importants ($n)',
                isSelected: _starredOnly,
                onPressed: () => setState(() => _starredOnly = !_starredOnly),
                icon: const Icon(Icons.star_outline_rounded),
                selectedIcon: const Icon(Icons.star_rounded, color: Color(0xFFF5B400)),
              );
            },
          ),
          IconButton(
            tooltip: 'Écrire sur WhatsApp',
            onPressed: () => openExternal(context, supportWhatsApp('Bonjour Kickas, ')),
            icon: const Icon(Icons.chat_outlined),
          ),
        ],
      ),
      body: BlocConsumer<ConversationCubit, ConversationState>(
        listenWhen: (a, b) => (b.error != null && a.error != b.error) || a.messages.length != b.messages.length,
        listener: (context, state) {
          if (state.error != null) showSnack(context, state.error!, error: true);
          // Nouveau message du vendeur pendant qu'on lit plus haut : pastille sur le bouton « descendre ».
          final n = state.messages.length;
          if (n > _lastCount && _lastCount > 0 && _showDown && !state.messages.last.fromClient) {
            setState(() => _newWhileAway += n - _lastCount);
          }
          _lastCount = n;
        },
        builder: (context, state) {
          if (state.status.isFailure) {
            return ErrorView(message: state.error ?? '', onRetry: context.read<ConversationCubit>().refresh);
          }
          final conv = state.conversation;
          if (conv == null) return const LoadingView();
          _freezeUnread(conv);
          if (_lastCount == 0) _lastCount = conv.messages.length;
          final shown = _starredOnly ? conv.messages.where((m) => m.starred).toList() : conv.messages;
          final entries = _entries(shown).reversed.toList();
          final replying = state.replyingTo;
          final pins = conv.pinned;
          final pin = pins.isEmpty ? null : pins[_pinIndex % pins.length];
          return ChatWallpaper(
            child: Column(
              children: [
                if (pin != null)
                  PinnedBar(
                    quote: pin,
                    index: _pinIndex % pins.length,
                    count: pins.length,
                    onTap: () {
                      setState(() => _pinIndex++); // le toucher suivant montre l'épinglé suivant
                      WidgetsBinding.instance.addPostFrameCallback((_) => _jumpTo(pin.id));
                    },
                  ),
                Expanded(
                  child: Stack(
                    children: [
                      if (_starredOnly && shown.isEmpty)
                        const EmptyView(
                          icon: Icons.star_outline_rounded,
                          title: 'Aucun message important',
                          message: 'Appui long sur un message → « Marquer comme important ».',
                        )
                      else
                        ListView.builder(
                          key: _listKey,
                          controller: _scroll,
                          reverse: true,
                          padding: const EdgeInsets.only(top: 8, bottom: 6),
                          itemCount: entries.length,
                          itemBuilder: (_, i) => switch (entries[i]) {
                            _NoticeEntry() => const ChatNotice(),
                            _DayEntry(:final day) => DateChip(ChatDates.dayLabel(day)),
                            _UnreadEntry(:final count) => UnreadDivider(count),
                            _MessageEntry(:final message, :final first) => SwipeToReply(
                              key: _keyFor(message.id),
                              enabled: !message.pending && !message.deleted,
                              onReply: () => _reply(message),
                              child: ChatBubble(
                                message: message,
                                firstInGroup: first,
                                read: message.fromClient && conv.isRead(message),
                                highlighted: _flash == message.id,
                                selected: _selected == message.id,
                                onLongPress: message.pending ? null : () => _actions(message),
                                onQuoteTap: message.replyTo == null ? null : () => _jumpTo(message.replyTo!.id),
                              ),
                            ),
                          },
                        ),
                      Positioned(
                        top: 8,
                        left: 0,
                        right: 0,
                        child: IgnorePointer(
                          child: AnimatedOpacity(
                            opacity: _floatingDay == null ? 0 : 1,
                            duration: const Duration(milliseconds: 200),
                            child: DateChip(_floatingDay ?? '', floating: true),
                          ),
                        ),
                      ),
                      Positioned(
                        right: 12,
                        bottom: 10,
                        child: AnimatedScale(
                          scale: _showDown ? 1 : 0,
                          duration: const Duration(milliseconds: 160),
                          child: ScrollDownButton(onTap: _toBottom, unread: _newWhileAway),
                        ),
                      ),
                    ],
                  ),
                ),
                ChatComposer(
                  controller: _input,
                  focusNode: _focus,
                  sending: state.sending,
                  onSend: _send,
                  onGallery: () => _sendPhoto(ImageSource.gallery),
                  onCamera: () => _sendPhoto(ImageSource.camera),
                  replying: replying == null ? null : MessageQuote.of(replying),
                  onCancelReply: context.read<ConversationCubit>().cancelReply,
                  onQuoteTap: replying == null ? null : () => _jumpTo(replying.id),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
