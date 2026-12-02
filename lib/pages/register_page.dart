import 'package:material_ui/material_ui.dart';

import '../services/api_service.dart';
import '../widgets/auth_fields.dart';
import 'verify_otp_page.dart';

/// Shown when the email is already registered to a verified account.
const String kAccountAlreadyRegisteredMessage =
    'Account already registered. Please log in.';

/// `EMAIL_ALREADY_EXISTS` from the backend (code `EMAIL_ALREADY_EXISTS`,
/// HTTP 409). Falls back to status/message matching for older backends.
bool _isEmailAlreadyExists(ApiException e) {
  if (e.code == 'EMAIL_ALREADY_EXISTS') return true;
  if (e.statusCode == 409) return true;
  final m = e.message.toLowerCase();
  return m.contains('already registered') ||
      m.contains('already exists') ||
      m.contains('unable to create account');
}

/// Sign-up screen: name + email + password, then hands off to the OTP
/// verification step (the backend only issues a session after that).
class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();

  bool _loading = false;
  String? _error;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final res = await ApiService.instance.register(
        name: _name.text,
        email: _email.text,
        password: _password.text,
      );
      if (!mounted) return;
      final email = (res['email'] as String?) ?? _email.text.trim();
      // Registration only starts the flow — the OTP screen completes it.
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => VerifyOtpPage(email: email)),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = _isEmailAlreadyExists(e)
            ? kAccountAlreadyRegisteredMessage
            : e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Something went wrong. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 32),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  IconButton(
                    onPressed: _loading
                        ? null
                        : () => Navigator.of(context).pop(),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints.tightFor(
                      width: 40,
                      height: 40,
                    ),
                    icon: const Icon(
                      Icons.arrow_back_ios_new,
                      color: Colors.white,
                      size: 19,
                    ),
                  ),
                  const SizedBox(height: 8),
                  // Brand row: orange chat dot + name.
                  Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: const BoxDecoration(
                          shape: BoxShape.circle,
                          color: Color(0xFFF26A1B),
                        ),
                        child: const Icon(
                          Icons.chat_bubble_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 11),
                      const Text(
                        'Guff Sansar',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 30),
                  const Text(
                    'Create your account',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 29,
                      fontWeight: FontWeight.w800,
                      height: 1.15,
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Sign up to keep the guff going.',
                    style: TextStyle(color: Color(0xFF9E9E9E), fontSize: 15),
                  ),
                  const SizedBox(height: 26),
                  if (_error != null) ...[
                    AuthError(message: _error!),
                    const SizedBox(height: 18),
                  ],
                  AuthTextField(
                    label: 'Full name',
                    controller: _name,
                    hint: 'How others will see you',
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.name],
                    enabled: !_loading,
                    validator: (v) {
                      final value = (v ?? '').trim();
                      if (value.isEmpty) return 'Name is required';
                      if (value.length > 60) return 'Name is too long';
                      return null;
                    },
                  ),
                  const SizedBox(height: 18),
                  AuthTextField(
                    label: 'Email',
                    controller: _email,
                    hint: 'you@example.com',
                    keyboardType: TextInputType.emailAddress,
                    textInputAction: TextInputAction.next,
                    autofillHints: const [AutofillHints.email],
                    enabled: !_loading,
                    validator: (v) {
                      final value = (v ?? '').trim();
                      if (value.isEmpty) return 'Email is required';
                      if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                          .hasMatch(value)) {
                        return 'Enter a valid email';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 18),
                  AuthTextField(
                    label: 'Password',
                    controller: _password,
                    hint: 'At least 8 characters',
                    obscure: true,
                    textInputAction: TextInputAction.done,
                    autofillHints: const [AutofillHints.newPassword],
                    enabled: !_loading,
                    onSubmitted: (_) => _submit(),
                    validator: (v) => (v ?? '').length < 8
                        ? 'Password must be at least 8 characters'
                        : null,
                  ),
                  const SizedBox(height: 26),
                  AuthButton(
                    label: 'Sign Up',
                    loading: _loading,
                    onPressed: _loading ? null : _submit,
                  ),
                  const SizedBox(height: 24),
                  Center(
                    child: Wrap(
                      alignment: WrapAlignment.center,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 6,
                      runSpacing: 8,
                      children: [
                        const Text(
                          'Already have an account?',
                          style: TextStyle(
                            color: Color(0xFF9E9E9E),
                            fontSize: 15,
                          ),
                        ),
                        GestureDetector(
                          onTap: _loading
                              ? null
                              : () => Navigator.of(context).pop(),
                          child: const Text(
                            'Log in',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
