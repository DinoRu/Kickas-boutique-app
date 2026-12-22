import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../app/theme/app_colors.dart';
import '../../domain/entities/ci_phone.dart';

/// Drapeau ivoirien (orange, blanc, vert), dessiné : pas d'image ni d'emoji.
class CiFlag extends StatelessWidget {
  const CiFlag({super.key, this.height = 16});

  final double height;

  @override
  Widget build(BuildContext context) {
    final w = height * 0.5;
    return ExcludeSemantics(
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(3),
          border: Border.all(color: AppColors.border),
        ),
        clipBehavior: Clip.antiAlias,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final c in const [Color(0xFFF77F00), Colors.white, Color(0xFF009E60)])
              Container(width: w, height: height, color: c),
          ],
        ),
      ),
    );
  }
}

/// Champ du numéro : indicatif +225 fixe, chiffres groupés par deux, opérateur reconnu.
class PhoneNumberField extends StatelessWidget {
  const PhoneNumberField({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.onSubmitted,
    this.error,
    this.enabled = true,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final VoidCallback onSubmitted;
  final String? error;
  final bool enabled;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([controller, focusNode]),
      builder: (context, _) {
        final digits = CiPhone.digits(controller.text);
        final op = CiOperator.of(digits);
        final borderColor = error != null
            ? AppColors.danger
            : focusNode.hasFocus
            ? AppColors.orange
            : AppColors.border;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AnimatedContainer(
              duration: const Duration(milliseconds: 150),
              height: 60,
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: borderColor, width: focusNode.hasFocus || error != null ? 2 : 1.2),
              ),
              child: Row(
                children: [
                  const SizedBox(width: 14),
                  const CiFlag(),
                  const SizedBox(width: 8),
                  Text(
                    '+225',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: AppColors.ink),
                  ),
                  Container(
                    width: 1,
                    height: 28,
                    margin: const EdgeInsets.symmetric(horizontal: 12),
                    color: AppColors.border,
                  ),
                  Expanded(
                    child: TextField(
                      controller: controller,
                      focusNode: focusNode,
                      enabled: enabled,
                      keyboardType: TextInputType.phone,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.telephoneNumberNational],
                      inputFormatters: [CiPhoneInputFormatter()],
                      onSubmitted: (_) => onSubmitted(),
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.6,
                        color: AppColors.ink,
                      ),
                      decoration: InputDecoration(
                        hintText: '07 00 00 00 00',
                        hintStyle: TextStyle(color: AppColors.faint, fontWeight: FontWeight.w600),
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        disabledBorder: InputBorder.none,
                        filled: false,
                        isCollapsed: true,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),
                  ),
                  if (digits.isNotEmpty && enabled)
                    IconButton(
                      tooltip: 'Effacer le numéro',
                      onPressed: controller.clear,
                      icon: Icon(Icons.cancel, size: 20, color: AppColors.faint),
                    )
                  else
                    const SizedBox(width: 14),
                ],
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 22,
              child: AnimatedSwitcher(
                duration: const Duration(milliseconds: 180),
                child: error != null
                    ? Row(
                        key: const ValueKey('error'),
                        children: [
                          Icon(Icons.error_outline, size: 16, color: AppColors.danger),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              error!,
                              style: TextStyle(color: AppColors.danger, fontSize: 13, fontWeight: FontWeight.w600),
                            ),
                          ),
                        ],
                      )
                    : op != null
                    ? Row(
                        key: ValueKey(op),
                        children: [
                          Container(
                            width: 8,
                            height: 8,
                            decoration: BoxDecoration(color: Color(op.color), shape: BoxShape.circle),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            'Numéro ${op.label}',
                            style: TextStyle(color: AppColors.muted, fontSize: 13, fontWeight: FontWeight.w600),
                          ),
                          if (digits.length == CiPhone.length) ...[
                            const SizedBox(width: 6),
                            Icon(Icons.check_circle, size: 15, color: AppColors.green),
                          ],
                        ],
                      )
                    : const SizedBox.shrink(),
              ),
            ),
          ],
        );
      },
    );
  }
}

/// Saisie du code à 6 chiffres : un champ invisible (remplissage automatique du SMS, collage)
/// sous six cases visibles.
class OtpCodeInput extends StatelessWidget {
  const OtpCodeInput({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.onCompleted,
    this.error = false,
    this.enabled = true,
    this.length = 6,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final ValueChanged<String> onCompleted;
  final bool error;
  final bool enabled;
  final int length;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Code à $length chiffres',
      child: GestureDetector(
        onTap: enabled ? focusNode.requestFocus : null,
        child: Stack(
          children: [
            // Le vrai champ, transparent, couvre les cases (toucher, coller, remplissage automatique).
            Positioned.fill(
              child: Opacity(
                opacity: 0,
                child: TextField(
                  controller: controller,
                  focusNode: focusNode,
                  enabled: enabled,
                  autofocus: true,
                  keyboardType: TextInputType.number,
                  autofillHints: const [AutofillHints.oneTimeCode],
                  showCursor: false,
                  enableInteractiveSelection: false,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(length)],
                  onChanged: (v) {
                    if (v.length == length) onCompleted(v);
                  },
                ),
              ),
            ),
            IgnorePointer(
              child: ListenableBuilder(
                listenable: Listenable.merge([controller, focusNode]),
                builder: (context, _) {
                  final text = controller.text;
                  return LayoutBuilder(
                    builder: (context, box) {
                      const gap = 8.0;
                      final size = ((box.maxWidth - gap * (length - 1)) / length).clamp(36.0, 54.0);
                      return Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          for (var i = 0; i < length; i++) ...[
                            if (i > 0) const SizedBox(width: gap),
                            _OtpBox(
                              size: size,
                              char: i < text.length ? text[i] : null,
                              active: focusNode.hasFocus && i == text.length.clamp(0, length - 1),
                              error: error,
                            ),
                          ],
                        ],
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OtpBox extends StatelessWidget {
  const _OtpBox({required this.size, required this.char, required this.active, required this.error});

  final double size;
  final String? char;
  final bool active;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final color = error
        ? AppColors.danger
        : active
        ? AppColors.orange
        : char != null
        ? AppColors.inkSoft
        : AppColors.border;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 140),
      width: size,
      height: size * 1.18,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: error ? AppColors.dangerSoft : (char != null ? AppColors.background : Colors.white),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color, width: active || error ? 2 : 1.2),
      ),
      child: Text(
        char ?? '',
        style: TextStyle(
          fontSize: size * 0.48,
          fontWeight: FontWeight.w800,
          color: error ? AppColors.danger : AppColors.ink,
        ),
      ),
    );
  }
}

/// Carte de choix (canal d'envoi, profil) : icône, titre, sous-titre, état sélectionné.
class ChoiceTile extends StatelessWidget {
  const ChoiceTile({
    super.key,
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
    this.hint,
    this.accent = AppColors.orange,
    this.vertical = false,
  });

  final IconData icon;
  final String label;
  final String? hint;
  final bool selected;
  final VoidCallback? onTap;
  final Color accent;

  /// Icône au-dessus du texte (tuiles étroites, trois par ligne).
  final bool vertical;

  @override
  Widget build(BuildContext context) {
    final iconBox = AnimatedContainer(
      duration: const Duration(milliseconds: 150),
      width: 38,
      height: 38,
      decoration: BoxDecoration(
        color: selected ? accent : AppColors.background,
        borderRadius: BorderRadius.circular(11),
      ),
      child: Icon(icon, size: 20, color: selected ? Colors.white : AppColors.inkSoft),
    );
    final texts = Column(
      crossAxisAlignment: vertical ? CrossAxisAlignment.center : CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          textAlign: vertical ? TextAlign.center : TextAlign.start,
          style: TextStyle(fontWeight: FontWeight.w800, fontSize: 14, color: AppColors.ink),
        ),
        if (hint != null)
          Text(
            hint!,
            textAlign: vertical ? TextAlign.center : TextAlign.start,
            style: TextStyle(fontSize: 12, color: AppColors.muted, height: 1.25),
          ),
      ],
    );
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? accent.withValues(alpha: 0.07) : AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            padding: EdgeInsets.symmetric(horizontal: vertical ? 8 : 12, vertical: 12),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: selected ? accent : AppColors.border, width: selected ? 2 : 1.2),
            ),
            child: vertical
                ? Column(mainAxisSize: MainAxisSize.min, children: [iconBox, const SizedBox(height: 8), texts])
                : Row(
                    children: [
                      iconBox,
                      const SizedBox(width: 10),
                      Expanded(child: texts),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// « Renvoyer le code dans 0:42 », puis le bouton « Renvoyer le code ».
class ResendCountdown extends StatefulWidget {
  const ResendCountdown({super.key, required this.resendAt, required this.onResend, this.clock = DateTime.now});

  final DateTime? resendAt;
  final VoidCallback onResend;
  final DateTime Function() clock;

  @override
  State<ResendCountdown> createState() => _ResendCountdownState();
}

class _ResendCountdownState extends State<ResendCountdown> {
  Timer? _timer;

  int get _left {
    final at = widget.resendAt;
    if (at == null) return 0;
    final s = (at.difference(widget.clock()).inMilliseconds / 1000).ceil();
    return s < 0 ? 0 : s;
  }

  @override
  void initState() {
    super.initState();
    _tick();
  }

  @override
  void didUpdateWidget(ResendCountdown old) {
    super.didUpdateWidget(old);
    if (old.resendAt != widget.resendAt) _tick();
  }

  void _tick() {
    _timer?.cancel();
    if (_left > 0) {
      _timer = Timer.periodic(const Duration(seconds: 1), (t) {
        if (!mounted) return;
        setState(() {});
        if (_left == 0) t.cancel();
      });
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final left = _left;
    if (left > 0) {
      final m = left ~/ 60;
      final s = (left % 60).toString().padLeft(2, '0');
      return Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.schedule, size: 16, color: AppColors.muted),
          const SizedBox(width: 6),
          Flexible(
            child: Text.rich(
              TextSpan(
                text: 'Renvoyer le code dans ',
                children: [
                  TextSpan(
                    text: '$m:$s',
                    style: TextStyle(fontWeight: FontWeight.w800, color: AppColors.ink),
                  ),
                ],
              ),
              style: TextStyle(color: AppColors.muted, fontSize: 14),
            ),
          ),
        ],
      );
    }
    return Center(
      child: TextButton.icon(
        onPressed: widget.onResend,
        style: TextButton.styleFrom(foregroundColor: AppColors.orangeDark),
        icon: const Icon(Icons.refresh, size: 18),
        label: const Text('Renvoyer le code', style: TextStyle(fontWeight: FontWeight.w800)),
      ),
    );
  }
}
