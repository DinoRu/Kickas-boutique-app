// import 'package:material_ui/material_ui.dart';
// import 'package:flutter_bloc/flutter_bloc.dart';
// import 'package:go_router/go_router.dart';

// import '../../../../app/router/routes.dart';
// import '../../../../core/di/injection.dart';
// import '../../../../shared/widgets/state_views.dart';
// import '../../domain/entities/register_input.dart';
// import '../bloc/auth_bloc.dart';
// // import '../cubit/register_cubit.dart';
// import '../widgets/auth_header.dart';

// class RegisterPage extends StatelessWidget {
//   const RegisterPage({super.key, this.from});

//   /// Page demandée avant l'inscription (`?from=`), conservée vers la connexion.
//   final String? from;

//   @override
//   Widget build(BuildContext context) {
//     return BlocProvider(
//       create: (_) => RegisterCubit(sl()),
//       child: _RegisterView(from: from),
//     );
//   }
// }

// class _RegisterView extends StatefulWidget {
//   const _RegisterView({this.from});

//   final String? from;

//   @override
//   State<_RegisterView> createState() => _RegisterViewState();
// }

// class _RegisterViewState extends State<_RegisterView> {
//   final _form = GlobalKey<FormState>();
//   final _name = TextEditingController();
//   final _phone = TextEditingController();
//   final _email = TextEditingController();
//   final _username = TextEditingController();
//   final _password = TextEditingController();

//   //   @override
//   //   void dispose() {
//   //     for (final c in [_name, _phone, _email, _username, _password]) {
//   //     //   c.dispose();
//   //     }
//   //     super.dispose();
//   //   }

//   String? _required(String? v) => (v == null || v.trim().isEmpty) ? 'Champ obligatoire' : null;

//   void _submit() {
//     if (!_form.currentState!.validate()) return;
//     context.read<RegisterCubit>().submit(
//       RegisterInput(
//         name: _name.text.trim(),
//         phone: _phone.text.trim(),
//         email: _email.text.trim(),
//         username: _username.text.trim(),
//         password: _password.text,
//       ),
//     );
//   }

//   @override
//   Widget build(BuildContext context) {
//     return BlocListener<RegisterCubit, RegisterState>(
//       listener: (context, state) {
//         if (state.user != null) {
//           context.read<AuthBloc>().add(AuthLoggedIn(state.user!));
//         }
//         if (state.error != null) showSnack(context, state.error!, error: true);
//       },
//       child: Scaffold(
//         backgroundColor: Colors.white,
//         body: ListView(
//           padding: EdgeInsets.zero,
//           children: [
//             const AuthHeader(
//               title: 'Créer votre compte',
//               subtitle: 'Gratuit et immédiat : commandez, suivez vos livraisons et échangez avec le vendeur.',
//             ),
//             Padding(
//               padding: const EdgeInsets.all(20),
//               child: Form(
//                 key: _form,
//                 child: AutofillGroup(
//                   child: Column(
//                     crossAxisAlignment: CrossAxisAlignment.stretch,
//                     spacing: 12,
//                     children: [
//                       TextFormField(
//                         controller: _name,
//                         validator: _required,
//                         autofillHints: const [AutofillHints.name],
//                         decoration: const InputDecoration(labelText: 'Nom ou raison sociale *'),
//                       ),
//                       TextFormField(
//                         controller: _phone,
//                         validator: _required,
//                         keyboardType: TextInputType.phone,
//                         autofillHints: const [AutofillHints.telephoneNumber],
//                         decoration: const InputDecoration(labelText: 'Téléphone *', hintText: '+225 07 00 00 00 00'),
//                       ),
//                       TextFormField(
//                         controller: _email,
//                         keyboardType: TextInputType.emailAddress,
//                         autofillHints: const [AutofillHints.email],
//                         decoration: const InputDecoration(labelText: 'E-mail (facultatif)'),
//                       ),
//                       TextFormField(
//                         controller: _username,
//                         validator: _required,
//                         autofillHints: const [AutofillHints.newUsername],
//                         decoration: const InputDecoration(labelText: 'Identifiant *'),
//                       ),
//                       TextFormField(
//                         controller: _password,
//                         obscureText: true,
//                         autofillHints: const [AutofillHints.newPassword],
//                         validator: (v) => (v == null || v.length < 8) ? '8 caractères au minimum' : null,
//                         decoration: const InputDecoration(labelText: 'Mot de passe *'),
//                       ),
//                       const SizedBox(height: 8),
//                       BlocBuilder<RegisterCubit, RegisterState>(
//                         builder: (context, state) => FilledButton(
//                           onPressed: state.submitting ? null : _submit,
//                           child: Text(state.submitting ? 'Création…' : 'Créer mon compte'),
//                         ),
//                       ),
//                       TextButton(
//                         onPressed: () => context.go(
//                           widget.from == null
//                               ? Routes.login
//                               : Uri(path: Routes.login, queryParameters: {'from': widget.from}).toString(),
//                         ),
//                         child: const Text('Déjà client ? Se connecter'),
//                       ),
//                     ],
//                   ),
//                 ),
//               ),
//             ),
//           ],
//         ),
//       ),
//     );
//   }
// }
