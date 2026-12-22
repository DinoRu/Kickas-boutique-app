// import 'package:flutter/gestures.dart';
// import 'package:material_ui/material_ui.dart';
// import 'package:flutter_bloc/flutter_bloc.dart';
// import 'package:go_router/go_router.dart';

// import '../../../../app/router/routes.dart';
// import '../../../../app/theme/app_colors.dart';
// import '../../../../core/config/env.dart';
// import '../../../../core/di/injection.dart';
// import '../../../../shared/support/support_links.dart';
// import '../bloc/auth_bloc.dart';

// // import '../cubit/login_cubit.dart';
// // import '../widgets/auth_header.dart';

// class LoginPage extends StatelessWidget {
//   const LoginPage({super.key, this.from});

//   /// Page demandée avant la connexion (`?from=`), conservée vers l'inscription.
//   final String? from;

//   @override
//   Widget build(BuildContext context) {
//     return BlocProvider(
//       create: (_) => LoginCubit(sl()),
//       child: _LoginView(from: from),
//     );
//   }
// }

// class _LoginView extends StatefulWidget {
//   const _LoginView({this.from});

//   final String? from;

//   @override
//   State<_LoginView> createState() => _LoginViewState();
// }

// class _LoginViewState extends State<_LoginView> {
//   final _username = TextEditingController();
//   final _password = TextEditingController();
//   final _passwordFocus = FocusNode();
//   bool _obscure = true;

//   @override
//   void dispose() {
//     _passwordFocus.dispose();
//     super.dispose();
//   }

//   void _submit() {
//     FocusScope.of(context).unfocus();
//     context.read<LoginCubit>().submit(_username.text, _password.text);
//   }

//   String _withFrom(String path) => widget.from == null
//       ? path
//       : Uri(path: path, queryParameters: {'from': widget.from}).toString();

//   @override
//   Widget build(BuildContext context) {
//     final sessionMessage = context.select((AuthBloc b) => b.state.message);
//     return BlocListener<LoginCubit, LoginState>(
//       listenWhen: (a, b) => b.user != null && a.user != b.user,
//       listener: (context, state) =>
//           context.read<AuthBloc>().add(AuthLoggedIn(state.user!)),
//       child: Scaffold(
//         backgroundColor: Colors.white,
//         body: ListView(
//           padding: EdgeInsets.zero,
//           keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
//           children: [
//             const AuthHeader(
//               title: 'Bon retour sur Kickas',
//               subtitle: 'Connectez-vous pour retrouver votre panier, vos commandes et vos véhicules.',
//               trust: true,
//             ),
//             Padding(
//               padding: const EdgeInsets.fromLTRB(20, 24, 20, 12),
//               child: BlocBuilder<LoginCubit, LoginState>(
//                 builder: (context, state) {
//                   final error = state.error ?? sessionMessage;
//                   return AutofillGroup(
//                     child: Column(
//                       crossAxisAlignment: CrossAxisAlignment.stretch,
//                       children: [
//                         if (error != null) _ErrorBanner(error),
//                         const _FieldLabel('Identifiant'),
//                         TextField(
//                           controller: _username,
//                           autofillHints: const [AutofillHints.username],
//                           textInputAction: TextInputAction.next,
//                           autocorrect: false,
//                           enableSuggestions: false,
//                           onSubmitted: (_) => _passwordFocus.requestFocus(),
//                           decoration: const InputDecoration(
//                             hintText: 'Votre identifiant de connexion',
//                             prefixIcon: Icon(Icons.person_outline),
//                           ),
//                         ),
//                         const SizedBox(height: 16),
//                         const _FieldLabel('Mot de passe'),
//                         TextField(
//                           controller: _password,
//                           focusNode: _passwordFocus,
//                           obscureText: _obscure,
//                           autofillHints: const [AutofillHints.password],
//                           textInputAction: TextInputAction.done,
//                           onSubmitted: (_) => _submit(),
//                           decoration: InputDecoration(
//                             hintText: 'Votre mot de passe',
//                             prefixIcon: const Icon(Icons.lock_outline),
//                             suffixIcon: IconButton(
//                               tooltip: _obscure
//                                   ? 'Afficher le mot de passe'
//                                   : 'Masquer le mot de passe',
//                               icon: Icon(
//                                 _obscure
//                                     ? Icons.visibility_outlined
//                                     : Icons.visibility_off_outlined,
//                               ),
//                               onPressed: () =>
//                                   setState(() => _obscure = !_obscure),
//                             ),
//                           ),
//                         ),
//                         Align(
//                           alignment: Alignment.centerRight,
//                           child: TextButton(
//                             onPressed: () =>
//                                 _forgotPassword(context, _username.text),
//                             style: TextButton.styleFrom(
//                               padding: const EdgeInsets.symmetric(
//                                 horizontal: 4,
//                               ),
//                               minimumSize: const Size(0, 40),
//                               foregroundColor: AppColors.orangeDark,
//                               textStyle: const TextStyle(
//                                 fontSize: 13,
//                                 fontWeight: FontWeight.w700,
//                               ),
//                             ),
//                             child: const Text('Mot de passe oublié ?'),
//                           ),
//                         ),
//                         const SizedBox(height: 12),
//                         FilledButton(
//                           onPressed: state.submitting ? null : _submit,
//                           child: state.submitting
//                               ? const SizedBox.square(
//                                   dimension: 22,
//                                   child: CircularProgressIndicator(
//                                     strokeWidth: 2.5,
//                                     color: Colors.white,
//                                   ),
//                                 )
//                               : const Text('Se connecter'),
//                         ),
//                         const SizedBox(height: 24),
//                         const _OrDivider('Nouveau sur Kickas ?'),
//                         const SizedBox(height: 16),
//                         OutlinedButton.icon(
//                           onPressed: () =>
//                               context.go(_withFrom(Routes.register)),
//                           icon: const Icon(
//                             Icons.person_add_alt_1_outlined,
//                             size: 20,
//                           ),
//                           label: const Text('Créer un compte gratuit'),
//                         ),
//                         const SizedBox(height: 20),
//                         _HelpRow(
//                           onTap: () => openExternal(
//                             context,
//                             supportWhatsApp(_helpMessage(_username.text)),
//                           ),
//                         ),
//                       ],
//                     ),
//                   );
//                 },
//               ),
//             ),
//             const _LegalNotice(),
//             SizedBox(height: MediaQuery.paddingOf(context).bottom + 16),
//           ],
//         ),
//       ),
//     );
//   }
// }

// String _helpMessage(String username) => username.trim().isEmpty
//     ? "Bonjour Kickas, j'ai besoin d'aide pour me connecter à l'application."
//     : "Bonjour Kickas, j'ai besoin d'aide pour me connecter. Mon identifiant : ${username.trim()}";

// String _resetMessage(String username) => username.trim().isEmpty
//     ? "Bonjour Kickas, j'ai oublié mon mot de passe. Mon numéro de téléphone : "
//     : "Bonjour Kickas, j'ai oublié mon mot de passe. Mon identifiant : ${username.trim()}";

// /// Pas de réinitialisation automatique côté serveur : le service client la fait sur WhatsApp,
// /// après avoir vérifié le numéro du compte.
// Future<void> _forgotPassword(BuildContext context, String username) {
//   return showModalBottomSheet<void>(
//     context: context,
//     showDragHandle: true,
//     backgroundColor: Colors.white,
//     builder: (sheet) => SafeArea(
//       child: Padding(
//         padding: const EdgeInsets.fromLTRB(24, 0, 24, 20),
//         child: Column(
//           mainAxisSize: MainAxisSize.min,
//           crossAxisAlignment: CrossAxisAlignment.stretch,
//           children: [
//             Align(
//               alignment: Alignment.centerLeft,
//               child: Container(
//                 alignment: Alignment.center,
//                 width: 52,
//                 height: 52,
//                 decoration: BoxDecoration(
//                   color: AppColors.orangeSoft,
//                   borderRadius: BorderRadius.circular(16),
//                 ),
//                 child: const Icon(
//                   Icons.lock_reset,
//                   color: AppColors.orangeDark,
//                   size: 28,
//                 ),
//               ),
//             ),
//             const SizedBox(height: 16),
//             const Text(
//               'Mot de passe oublié',
//               style: TextStyle(
//                 fontSize: 20,
//                 fontWeight: FontWeight.w800,
//                 color: AppColors.ink,
//               ),
//             ),
//             const SizedBox(height: 8),
//             const Text(
//               'Écrivez-nous sur WhatsApp depuis le numéro de votre compte. Nous vérifions votre identité '
//               'et vous aidons à choisir un nouveau mot de passe.',
//               style: TextStyle(color: AppColors.muted, height: 1.4),
//             ),
//             const SizedBox(height: 20),
//             FilledButton.icon(
//               style: FilledButton.styleFrom(backgroundColor: AppColors.green),
//               onPressed: () {
//                 Navigator.of(sheet).pop();
//                 openExternal(context, supportWhatsApp(_resetMessage(username)));
//               },
//               icon: const Icon(Icons.chat_outlined, size: 20),
//               label: const Text('Écrire sur WhatsApp'),
//             ),
//             const SizedBox(height: 8),
//             TextButton(
//               onPressed: () => Navigator.of(sheet).pop(),
//               child: const Text('Annuler'),
//             ),
//           ],
//         ),
//       ),
//     ),
//   );
// }

// class _FieldLabel extends StatelessWidget {
//   const _FieldLabel(this.text);

//   final String text;

//   @override
//   Widget build(BuildContext context) {
//     return Padding(
//       padding: const EdgeInsets.only(bottom: 6),
//       child: Text(
//         text,
//         style: const TextStyle(
//           fontSize: 13,
//           fontWeight: FontWeight.w700,
//           color: AppColors.ink,
//         ),
//       ),
//     );
//   }
// }

// class _OrDivider extends StatelessWidget {
//   const _OrDivider(this.text);

//   final String text;

//   @override
//   Widget build(BuildContext context) {
//     return Row(
//       children: [
//         const Expanded(child: Divider(color: AppColors.border)),
//         Flexible(
//           flex: 3,
//           child: Padding(
//             padding: const EdgeInsets.symmetric(horizontal: 12),
//             child: Text(
//               text,
//               textAlign: TextAlign.center,
//               style: const TextStyle(color: AppColors.muted, fontSize: 13),
//             ),
//           ),
//         ),
//         const Expanded(child: Divider(color: AppColors.border)),
//       ],
//     );
//   }
// }

// class _HelpRow extends StatelessWidget {
//   const _HelpRow({required this.onTap});

//   final VoidCallback onTap;

//   @override
//   Widget build(BuildContext context) {
//     return Material(
//       color: AppColors.greenSoft,
//       borderRadius: BorderRadius.circular(14),
//       child: InkWell(
//         onTap: onTap,
//         borderRadius: BorderRadius.circular(14),
//         child: const Padding(
//           padding: EdgeInsets.symmetric(horizontal: 14, vertical: 12),
//           child: Row(
//             children: [
//               Icon(Icons.support_agent, color: AppColors.green),
//               SizedBox(width: 12),
//               Expanded(
//                 child: Text.rich(
//                   TextSpan(
//                     text: 'Besoin d’aide pour vous connecter ?\n',
//                     style: TextStyle(
//                       fontWeight: FontWeight.w700,
//                       color: AppColors.ink,
//                       height: 1.35,
//                     ),
//                     children: [
//                       TextSpan(
//                         text: 'Écrivez-nous sur WhatsApp',
//                         style: TextStyle(
//                           fontWeight: FontWeight.w500,
//                           color: AppColors.muted,
//                         ),
//                       ),
//                     ],
//                   ),
//                 ),
//               ),
//               Icon(Icons.chevron_right, color: AppColors.muted),
//             ],
//           ),
//         ),
//       ),
//     );
//   }
// }

// class _LegalNotice extends StatefulWidget {
//   const _LegalNotice();

//   @override
//   State<_LegalNotice> createState() => _LegalNoticeState();
// }

// class _LegalNoticeState extends State<_LegalNotice> {
//   late final _terms = TapGestureRecognizer()
//     ..onTap = () => openExternal(context, Uri.parse(Env.termsUrl));
//   late final _privacy = TapGestureRecognizer()
//     ..onTap = () => openExternal(context, Uri.parse(Env.privacyUrl));

//   @override
//   void dispose() {
//     _terms.dispose();
//     _privacy.dispose();
//     super.dispose();
//   }

//   @override
//   Widget build(BuildContext context) {
//     const link = TextStyle(
//       color: AppColors.ink,
//       fontWeight: FontWeight.w600,
//       decoration: TextDecoration.underline,
//     );
//     return Padding(
//       padding: const EdgeInsets.symmetric(horizontal: 32),
//       child: Text.rich(
//         TextSpan(
//           text: 'En continuant, vous acceptez nos ',
//           children: [
//             TextSpan(
//               text: 'conditions de vente',
//               style: link,
//               recognizer: _terms,
//             ),
//             const TextSpan(text: ' et notre '),
//             TextSpan(
//               text: 'politique de confidentialité',
//               style: link,
//               recognizer: _privacy,
//             ),
//             const TextSpan(text: '.'),
//           ],
//         ),
//         textAlign: TextAlign.center,
//         style: const TextStyle(
//           fontSize: 12,
//           color: AppColors.muted,
//           height: 1.4,
//         ),
//       ),
//     );
//   }
// }

// class _ErrorBanner extends StatelessWidget {
//   const _ErrorBanner(this.message);

//   final String message;

//   @override
//   Widget build(BuildContext context) {
//     return Container(
//       margin: const EdgeInsets.only(bottom: 16),
//       padding: const EdgeInsets.all(12),
//       decoration: BoxDecoration(
//         color: AppColors.dangerSoft,
//         borderRadius: BorderRadius.circular(12),
//         border: Border.all(color: const Color(0xFFFECACA)),
//       ),
//       child: Row(
//         crossAxisAlignment: CrossAxisAlignment.start,
//         children: [
//           const Icon(Icons.error_outline, color: AppColors.danger, size: 20),
//           const SizedBox(width: 10),
//           Expanded(
//             child: Text(
//               message,
//               style: const TextStyle(
//                 color: AppColors.danger,
//                 fontWeight: FontWeight.w600,
//               ),
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }
