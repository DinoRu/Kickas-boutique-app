import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/router/routes.dart';
import '../../../../app/theme/app_colors.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../shared/widgets/app_network_image.dart';
import '../../domain/entities/message.dart';
import '../chat_dates.dart';

/// Couleurs de la discussion, proches de WhatsApp pour un repère immédiat.
abstract final class ChatColors {
  static bool get _dark => AppColors.isDark;
  static Color get wallpaper => _dark ? const Color(0xFF0B141A) : const Color(0xFFEFEAE2);
  static Color get mine => _dark ? const Color(0xFF005C4B) : const Color(0xFFD9FDD3);
  static Color get theirs => _dark ? const Color(0xFF202C33) : Colors.white;
  static Color get text => _dark ? const Color(0xFFE9EDEF) : const Color(0xFF111B21);
  static Color get meta => _dark ? const Color(0xFF8696A0) : const Color(0xFF667781);
  static const read = Color(0xFF53BDEB);
  static const send = Color(0xFF00A884);
  static Color get chip => _dark ? const Color(0xFF182229) : Colors.white;
  static Color get notice => AppColors.warningSoft;
  static Color get unread => _dark ? const Color(0x99182229) : const Color(0x99FFFFFF);
  static const selected = Color(0x3353BDEB);
}

/// Fond de la discussion : beige WhatsApp et motif discret (roues, boulons) aux couleurs de l'atelier.
class ChatWallpaper extends StatelessWidget {
  const ChatWallpaper({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(color: ChatColors.wallpaper),
      child: CustomPaint(painter: _WallpaperPainter(), child: child),
    );
  }
}

class _WallpaperPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()
      ..color = const Color(0xFF7A6A55).withValues(alpha: 0.07)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    const step = 64.0;
    for (var y = 0.0, row = 0; y < size.height + step; y += step, row++) {
      for (var x = (row.isEven ? 0.0 : step / 2); x < size.width + step; x += step) {
        switch ((x ~/ step + row) % 3) {
          case 0: // roue
            canvas.drawCircle(Offset(x, y), 9, p);
            canvas.drawCircle(Offset(x, y), 3, p);
          case 1: // boulon hexagonal
            final path = Path();
            for (var i = 0; i < 6; i++) {
              final a = math.pi / 3 * i;
              final o = Offset(x + 7 * math.cos(a), y + 7 * math.sin(a));
              i == 0 ? path.moveTo(o.dx, o.dy) : path.lineTo(o.dx, o.dy);
            }
            canvas.drawPath(path..close(), p);
          default: // point
            canvas.drawCircle(Offset(x, y), 1.6, p..style = PaintingStyle.fill);
            p.style = PaintingStyle.stroke;
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Pastille de date centrée (« Aujourd'hui », « Hier », « 14 décembre »).
class DateChip extends StatelessWidget {
  const DateChip(this.label, {super.key, this.floating = false});

  final String label;

  /// Pastille flottante en haut de la liste pendant le défilement.
  final bool floating;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        margin: EdgeInsets.symmetric(vertical: floating ? 0 : 10),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
        decoration: BoxDecoration(
          color: ChatColors.chip,
          borderRadius: BorderRadius.circular(8),
          boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 1, offset: Offset(0, 1))],
        ),
        child: Text(
          label,
          style: TextStyle(fontSize: 12.5, color: ChatColors.meta, fontWeight: FontWeight.w500),
        ),
      ),
    );
  }
}

/// Bandeau « N messages non lus », posé avant le premier message non lu à l'ouverture.
class UnreadDivider extends StatelessWidget {
  const UnreadDivider(this.count, {super.key});

  final int count;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(vertical: 8),
      padding: const EdgeInsets.symmetric(vertical: 5),
      color: ChatColors.unread,
      alignment: Alignment.center,
      child: Text(
        count > 1 ? '$count messages non lus' : '1 message non lu',
        style: TextStyle(fontSize: 12.5, color: ChatColors.meta, fontWeight: FontWeight.w600),
      ),
    );
  }
}

/// Encadré d'information en tête de discussion (comme l'avis de chiffrement de WhatsApp).
class ChatNotice extends StatelessWidget {
  const ChatNotice({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        margin: const EdgeInsets.fromLTRB(28, 8, 28, 6),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(color: ChatColors.notice, borderRadius: BorderRadius.circular(8)),
        child: Text.rich(
          TextSpan(
            children: [
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: Padding(
                  padding: EdgeInsets.only(right: 4),
                  child: Icon(Icons.lock_outline, size: 13, color: ChatColors.meta),
                ),
              ),
              TextSpan(
                text:
                    'Vous échangez directement avec l\'équipe Kickas. Envoyez une référence ou une photo : '
                    'réponse en général dans l\'heure.',
              ),
            ],
          ),
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 12, height: 1.35, color: ChatColors.meta),
        ),
      ),
    );
  }
}

/// Bulle de message façon WhatsApp : pointe sur le premier message d'une série, heure et ✓✓ en bas
/// à droite (dans la dernière ligne quand elle a la place), citation, photo, fiche produit.
class ChatBubble extends StatelessWidget {
  const ChatBubble({
    super.key,
    required this.message,
    this.firstInGroup = true,
    this.read = false,
    this.highlighted = false,
    this.selected = false,
    this.onLongPress,
    this.onQuoteTap,
  });

  final Message message;
  final bool firstInGroup;

  /// Message du client lu par le vendeur (✓✓ bleus).
  final bool read;
  final bool highlighted;

  /// Sélectionné (menu ouvert) : voile bleuté sur toute la ligne.
  final bool selected;
  final VoidCallback? onLongPress;
  final VoidCallback? onQuoteTap;

  static const _tail = 8.0;

  @override
  Widget build(BuildContext context) {
    final m = message;
    final mine = m.fromClient;
    final bg = mine ? ChatColors.mine : ChatColors.theirs;
    final radius = BorderRadius.only(
      topLeft: Radius.circular(!mine && firstInGroup ? 0 : 8),
      topRight: Radius.circular(mine && firstInGroup ? 0 : 8),
      bottomLeft: const Radius.circular(8),
      bottomRight: const Radius.circular(8),
    );
    final hasPhoto = m.localPhotoPath != null || m.photoThumbnailUrl != null;
    final text = m.kind == MessageKind.photo && m.body.trim() == '📷 Photo' ? '' : m.body;
    final meta = _Meta(message: m, read: read, onPhoto: hasPhoto && text.isEmpty && !m.deleted);

    Widget content;
    if (m.deleted) {
      content = _textWithMeta(
        Text.rich(
          TextSpan(
            children: [
              WidgetSpan(
                alignment: PlaceholderAlignment.middle,
                child: Padding(
                  padding: EdgeInsets.only(right: 5),
                  child: Icon(Icons.block, size: 15, color: ChatColors.meta),
                ),
              ),
              TextSpan(text: mine ? 'Vous avez supprimé ce message' : 'Ce message a été supprimé'),
              WidgetSpan(child: SizedBox(width: meta.width + 6, height: 12)),
            ],
          ),
          style: TextStyle(fontSize: 14.5, color: ChatColors.meta, fontStyle: FontStyle.italic, height: 1.3),
        ),
        meta,
      );
    } else {
      content = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (m.forwarded)
            Padding(
              padding: EdgeInsets.fromLTRB(4, 2, 4, 2),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.shortcut_rounded, size: 15, color: ChatColors.meta),
                  SizedBox(width: 4),
                  Text(
                    'Transféré',
                    style: TextStyle(fontSize: 12.5, fontStyle: FontStyle.italic, color: ChatColors.meta),
                  ),
                ],
              ),
            ),
          if (m.replyTo != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: QuoteView(quote: m.replyTo!, inBubble: true, mine: mine, onTap: onQuoteTap),
            ),
          if (hasPhoto)
            Stack(
              children: [
                _Photo(message: m),
                if (text.isEmpty) Positioned(right: 6, bottom: 6, child: meta),
              ],
            ),
          if (m.item != null) _ItemCard(item: m.item!),
          if (text.isNotEmpty)
            Padding(
              padding: EdgeInsets.fromLTRB(4, hasPhoto || m.item != null ? 6 : 2, 4, 0),
              child: _textWithMeta(
                Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(text: text),
                      // Réserve la place de l'heure sur la dernière ligne (sinon elle passe dessous).
                      WidgetSpan(child: SizedBox(width: meta.width + 8, height: 12)),
                    ],
                  ),
                  style: TextStyle(fontSize: 15, color: ChatColors.text, height: 1.3),
                ),
                meta,
              ),
            )
          else if (!hasPhoto)
            Align(alignment: Alignment.centerRight, child: meta),
          if (m.order != null)
            TextButton(
              style: TextButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                minimumSize: const Size(0, 32),
                foregroundColor: AppColors.orangeDark,
              ),
              onPressed: () => context.push(Routes.order(m.order!.id)),
              child: Text('Voir la commande ${m.order!.orderNumber} ›'),
            ),
        ],
      );
    }

    final bubble = AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      padding: EdgeInsets.fromLTRB(4, 4, 4, m.deleted || text.isNotEmpty ? 5 : 4),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: radius,
        boxShadow: [
          const BoxShadow(color: Color(0x1F0B141A), blurRadius: 0.5, offset: Offset(0, 1)),
          if (highlighted) BoxShadow(color: AppColors.orange.withValues(alpha: 0.75), spreadRadius: 3),
        ],
      ),
      child: m.deleted ? Padding(padding: const EdgeInsets.fromLTRB(4, 2, 4, 0), child: content) : content,
    );

    return GestureDetector(
      onLongPress: onLongPress,
      behavior: HitTestBehavior.opaque,
      child: Container(
        color: selected ? ChatColors.selected : Colors.transparent,
        padding: EdgeInsets.fromLTRB(10, firstInGroup ? 6 : 1.5, 10, 1.5),
        child: Align(
          alignment: mine ? Alignment.centerRight : Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.8),
            child: Padding(
              padding: EdgeInsets.only(left: mine ? 0 : _tail, right: mine ? _tail : 0),
              child: firstInGroup
                  ? CustomPaint(
                      foregroundPainter: _TailPainter(color: bg, mine: mine),
                      child: bubble,
                    )
                  : bubble,
            ),
          ),
        ),
      ),
    );
  }

  Widget _textWithMeta(Widget text, _Meta meta) => Stack(
    children: [
      text,
      Positioned(right: 0, bottom: 0, child: meta),
    ],
  );
}

/// Pointe de la bulle (en haut, côté de l'auteur).
class _TailPainter extends CustomPainter {
  _TailPainter({required this.color, required this.mine});

  final Color color;
  final bool mine;

  @override
  void paint(Canvas canvas, Size size) {
    const w = ChatBubble._tail;
    final path = Path();
    if (mine) {
      path
        ..moveTo(size.width - 1, 0)
        ..lineTo(size.width + w, 0)
        ..quadraticBezierTo(size.width + 2, 4, size.width - 1, 11)
        ..close();
    } else {
      path
        ..moveTo(1, 0)
        ..lineTo(-w, 0)
        ..quadraticBezierTo(-2, 4, 1, 11)
        ..close();
    }
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _TailPainter old) => old.color != color || old.mine != mine;
}

/// Heure, marques (épinglé, important, signalé) et accusés de lecture d'un message.
class _Meta extends StatelessWidget {
  const _Meta({required this.message, required this.read, this.onPhoto = false});

  final Message message;
  final bool read;

  /// Posée sur une photo sans légende : texte blanc sur voile sombre.
  final bool onPhoto;

  double get width {
    var w = 34.0;
    if (message.fromClient) w += 19;
    if (message.pinned) w += 14;
    if (message.starred) w += 14;
    if (message.reported) w += 14;
    return w;
  }

  @override
  Widget build(BuildContext context) {
    final c = onPhoto ? Colors.white : ChatColors.meta;
    final m = message;
    final row = Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (m.pinned) ...[Icon(Icons.push_pin, size: 12, color: c), const SizedBox(width: 2)],
        if (m.starred) ...[
          const Icon(Icons.star_rounded, size: 13, color: Color(0xFFF5B400)),
          const SizedBox(width: 1),
        ],
        if (m.reported) ...[
          Icon(Icons.flag, size: 12, color: onPhoto ? c : AppColors.danger),
          const SizedBox(width: 2),
        ],
        Text(ChatDates.time(m.createdAt), style: TextStyle(fontSize: 11, color: c, height: 1)),
        if (m.fromClient && !m.deleted) ...[
          const SizedBox(width: 3),
          if (m.pending)
            Icon(Icons.schedule, size: 13, color: c)
          else
            Semantics(
              label: read ? 'Lu' : 'Envoyé',
              child: Icon(
                read ? Icons.done_all_rounded : Icons.done_rounded,
                size: 16,
                color: read ? ChatColors.read : c,
              ),
            ),
        ],
      ],
    );
    if (!onPhoto) return row;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(color: Colors.black.withValues(alpha: 0.35), borderRadius: BorderRadius.circular(10)),
      child: row,
    );
  }
}

/// Photo d'un message ; un toucher l'ouvre en plein écran (zoom).
class _Photo extends StatelessWidget {
  const _Photo({required this.message});

  final Message message;

  @override
  Widget build(BuildContext context) {
    final m = message;
    final image = m.localPhotoPath != null
        ? Image.file(File(m.localPhotoPath!), fit: BoxFit.cover)
        : AppNetworkImage(m.photoThumbnailUrl);
    return GestureDetector(
      onTap: m.pending || m.photoUrl == null
          ? null
          : () =>
                Navigator.of(context)
                    .push(MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => PhotoViewer(message: m))),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: SizedBox(
          width: 240,
          height: 240,
          child: Hero(tag: 'photo-${m.id}', child: image),
        ),
      ),
    );
  }
}

/// Photo en plein écran, avec zoom.
class PhotoViewer extends StatelessWidget {
  const PhotoViewer({super.key, required this.message});

  final Message message;

  @override
  Widget build(BuildContext context) {
    final m = message;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          title: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(m.fromClient ? 'Vous' : 'Allô Kickas', style: const TextStyle(fontSize: 16)),
              if (m.createdAt != null)
                Text(
                  '${ChatDates.dayLabel(m.createdAt!)}, ${ChatDates.time(m.createdAt)}',
                  style: const TextStyle(fontSize: 12, color: Colors.white70),
                ),
            ],
          ),
        ),
        body: Center(
          child: InteractiveViewer(
            maxScale: 5,
            child: Hero(
              tag: 'photo-${m.id}',
              child: AppNetworkImage(m.photoUrl, fit: BoxFit.contain),
            ),
          ),
        ),
      ),
    );
  }
}

class _ItemCard extends StatelessWidget {
  const _ItemCard({required this.item});

  final MessageProductCard item;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.04),
      borderRadius: BorderRadius.circular(6),
      child: InkWell(
        borderRadius: BorderRadius.circular(6),
        onTap: () => context.push(Routes.product(item.id)),
        child: Padding(
          padding: const EdgeInsets.all(6),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: SizedBox.square(dimension: 48, child: AppNetworkImage(item.thumbnailUrl)),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.designation,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontWeight: FontWeight.w700, color: ChatColors.text),
                    ),
                    Text(
                      Fmt.price(item.priceTtc),
                      style: TextStyle(fontSize: 12.5, color: AppColors.orangeDark, fontWeight: FontWeight.w600),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Citation d'un message : dans une bulle (au-dessus de la réponse) ou dans la zone de saisie.
class QuoteView extends StatelessWidget {
  const QuoteView({super.key, required this.quote, this.inBubble = false, this.mine = false, this.onTap});

  final MessageQuote quote;
  final bool inBubble;

  /// Dans une bulle du client (verte).
  final bool mine;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final who = quote.fromClient ? 'Vous' : (quote.senderName ?? 'Allô Kickas');
    final accent = quote.fromClient ? ChatColors.send : AppColors.pro;
    final bg = inBubble
        ? (mine ? (AppColors.isDark ? const Color(0xFF0A4A3D) : const Color(0xFFC7EDC0)) : AppColors.surfaceAlt)
        : AppColors.surfaceAlt;
    return Semantics(
      button: onTap != null,
      label: 'Réponse à $who : ${quote.preview}',
      excludeSemantics: true,
      child: Material(
        color: bg,
        borderRadius: BorderRadius.circular(6),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Container(
            decoration: BoxDecoration(
              border: Border(left: BorderSide(color: accent, width: 4)),
            ),
            padding: const EdgeInsets.fromLTRB(8, 5, 8, 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        who,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, fontWeight: FontWeight.w700, color: accent),
                      ),
                      const SizedBox(height: 1),
                      Text(
                        quote.preview,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 13, height: 1.3, color: ChatColors.meta),
                      ),
                    ],
                  ),
                ),
                if (quote.photoThumbnailUrl != null) ...[
                  const SizedBox(width: 8),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: SizedBox.square(dimension: 40, child: AppNetworkImage(quote.photoThumbnailUrl)),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Glisser une bulle vers la droite pour y répondre (comme sur WhatsApp) : une flèche apparaît,
/// une petite vibration confirme quand le seuil est atteint, et la bulle revient en place.
class SwipeToReply extends StatefulWidget {
  const SwipeToReply({super.key, required this.child, required this.onReply, this.enabled = true});

  final Widget child;
  final VoidCallback onReply;
  final bool enabled;

  @override
  State<SwipeToReply> createState() => _SwipeToReplyState();
}

class _SwipeToReplyState extends State<SwipeToReply> with SingleTickerProviderStateMixin {
  static const _threshold = 64.0;
  static const _max = 84.0;
  late final _back = AnimationController(vsync: this, duration: const Duration(milliseconds: 180));
  double _dx = 0;
  bool _armed = false;

  @override
  void initState() {
    super.initState();
    _back.addListener(() => setState(() => _dx = _dx * (1 - _back.value)));
  }

  @override
  void dispose() {
    _back.dispose();
    super.dispose();
  }

  void _update(DragUpdateDetails d) {
    _back.stop();
    setState(() => _dx = (_dx + d.delta.dx).clamp(0, _max));
    if (!_armed && _dx >= _threshold) {
      _armed = true;
      HapticFeedback.lightImpact();
    } else if (_armed && _dx < _threshold) {
      _armed = false;
    }
  }

  void _end([DragEndDetails? _]) {
    if (_armed) widget.onReply();
    _armed = false;
    _back.forward(from: 0);
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled) return widget.child;
    final t = (_dx / _threshold).clamp(0.0, 1.0);
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onHorizontalDragUpdate: _update,
      onHorizontalDragEnd: _end,
      onHorizontalDragCancel: _end,
      child: Stack(
        alignment: Alignment.centerLeft,
        children: [
          Positioned(
            left: 8,
            child: Opacity(
              opacity: t,
              child: Transform.scale(
                scale: 0.6 + 0.4 * t,
                child: Container(
                  width: 32,
                  height: 32,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: _armed ? 1 : 0.8),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(Icons.reply, size: 18, color: ChatColors.meta),
                ),
              ),
            ),
          ),
          Transform.translate(offset: Offset(_dx, 0), child: widget.child),
        ],
      ),
    );
  }
}

/// Bandeau des messages épinglés : toucher ramène au message (puis passe au suivant).
class PinnedBar extends StatelessWidget {
  const PinnedBar({super.key, required this.quote, required this.index, required this.count, required this.onTap});

  final MessageQuote quote;
  final int index;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      child: InkWell(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            border: Border(bottom: BorderSide(color: AppColors.border)),
          ),
          padding: const EdgeInsets.fromLTRB(12, 7, 14, 7),
          child: Row(
            children: [
              // Un trait par message épinglé, le courant en couleur (comme WhatsApp).
              Column(
                children: [
                  for (var i = 0; i < count; i++)
                    Container(
                      width: 3,
                      height: count == 1 ? 32 : (32 - 2.0 * (count - 1)) / count,
                      margin: EdgeInsets.only(top: i == 0 ? 0 : 2),
                      decoration: BoxDecoration(
                        color: i == index ? ChatColors.send : AppColors.borderStrong,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                ],
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      count > 1 ? 'Message épinglé ${index + 1}/$count' : 'Message épinglé',
                      style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: ChatColors.send),
                    ),
                    Text(
                      quote.preview,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 13.5, color: ChatColors.text),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(Icons.push_pin_outlined, size: 18, color: ChatColors.meta),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bouton rond « descendre en bas », avec le nombre de nouveaux messages reçus entre-temps.
class ScrollDownButton extends StatelessWidget {
  const ScrollDownButton({super.key, required this.onTap, this.unread = 0});

  final VoidCallback onTap;
  final int unread;

  @override
  Widget build(BuildContext context) {
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Material(
          color: AppColors.surface,
          shape: const CircleBorder(),
          elevation: 2,
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox.square(
              dimension: 42,
              child: Icon(
                Icons.keyboard_double_arrow_down_rounded,
                color: ChatColors.meta,
                semanticLabel: 'Aller en bas',
              ),
            ),
          ),
        ),
        if (unread > 0)
          Positioned(
            top: -6,
            right: -2,
            child: Container(
              constraints: const BoxConstraints(minWidth: 20),
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              decoration: BoxDecoration(color: ChatColors.send, borderRadius: BorderRadius.circular(10)),
              child: Text(
                '$unread',
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.white, fontSize: 11.5, fontWeight: FontWeight.w700),
              ),
            ),
          ),
      ],
    );
  }
}

/// Zone de saisie façon WhatsApp : champ arrondi (citation dedans), pièce jointe, appareil photo,
/// et bouton rond d'envoi.
class ChatComposer extends StatelessWidget {
  const ChatComposer({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.onSend,
    required this.onGallery,
    required this.onCamera,
    this.replying,
    this.onCancelReply,
    this.onQuoteTap,
    this.sending = false,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onSend;
  final VoidCallback onGallery;
  final VoidCallback onCamera;
  final MessageQuote? replying;
  final VoidCallback? onCancelReply;
  final VoidCallback? onQuoteTap;
  final bool sending;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(6, 4, 6, 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: const [BoxShadow(color: Color(0x14000000), blurRadius: 1, offset: Offset(0, 1))],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (replying != null)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
                        child: Stack(
                          children: [
                            SizedBox(
                              width: double.infinity,
                              child: QuoteView(quote: replying!, onTap: onQuoteTap),
                            ),
                            Positioned(
                              top: 0,
                              right: 0,
                              child: IconButton(
                                tooltip: 'Annuler la réponse',
                                visualDensity: VisualDensity.compact,
                                iconSize: 18,
                                onPressed: onCancelReply,
                                icon: Icon(Icons.close, color: ChatColors.meta),
                              ),
                            ),
                          ],
                        ),
                      ),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        const SizedBox(width: 16),
                        Expanded(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            child: TextField(
                              controller: controller,
                              focusNode: focusNode,
                              minLines: 1,
                              maxLines: 6,
                              textCapitalization: TextCapitalization.sentences,
                              style: TextStyle(fontSize: 16, color: ChatColors.text),
                              decoration: InputDecoration(
                                hintText: replying != null ? 'Votre réponse…' : 'Message',
                                hintStyle: TextStyle(color: ChatColors.meta, fontSize: 16),
                                // Le thème de l'app encadre les champs : ici, champ nu dans la bulle blanche.
                                border: InputBorder.none,
                                enabledBorder: InputBorder.none,
                                focusedBorder: InputBorder.none,
                                filled: false,
                                isDense: true,
                                contentPadding: EdgeInsets.zero,
                              ),
                            ),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Joindre une photo',
                          onPressed: sending ? null : onGallery,
                          icon: Transform.rotate(
                            angle: -math.pi / 4,
                            child: Icon(Icons.attach_file_rounded, color: ChatColors.meta),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Prendre une photo',
                          onPressed: sending ? null : onCamera,
                          icon: Icon(Icons.photo_camera_outlined, color: ChatColors.meta),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 6),
            Material(
              color: ChatColors.send,
              shape: const CircleBorder(),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: sending ? null : onSend,
                child: const SizedBox.square(
                  dimension: 48,
                  child: Icon(Icons.send_rounded, color: Colors.white, semanticLabel: 'Envoyer'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Choix du motif de signalement (et précisions facultatives).
class ReportSheet extends StatefulWidget {
  const ReportSheet({super.key});

  @override
  State<ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<ReportSheet> {
  ReportReason? _reason;
  final _comment = TextEditingController();

  @override
  void dispose() {
    _comment.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Signaler ce message', style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(
                'L\'équipe Kickas examine chaque signalement. Le vendeur n\'est pas prévenu.',
                style: TextStyle(color: AppColors.muted),
              ),
              const SizedBox(height: 8),
              RadioGroup<ReportReason>(
                groupValue: _reason,
                onChanged: (v) => setState(() => _reason = v),
                child: Column(
                  children: [
                    for (final r in ReportReason.values)
                      RadioListTile<ReportReason>(
                        value: r,
                        title: Text(r.label),
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                      ),
                  ],
                ),
              ),
              TextField(
                controller: _comment,
                maxLength: 500,
                minLines: 1,
                maxLines: 3,
                decoration: const InputDecoration(hintText: 'Précisions (facultatif)'),
              ),
              const SizedBox(height: 8),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: AppColors.danger,
                  minimumSize: const Size.fromHeight(48),
                ),
                onPressed: _reason == null ? null : () => Navigator.pop(context, (_reason!, _comment.text.trim())),
                child: const Text('Signaler'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
