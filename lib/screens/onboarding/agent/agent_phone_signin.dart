import 'dart:async';

import 'package:flexiphones/extensions/value_validation.dart';
import 'package:flexiphones/helpers/assets_helper.dart';
import 'package:flexiphones/helpers/snackbar_helper.dart';
import 'package:flexiphones/provider/provider_class.dart';
import 'package:flexiphones/shared_widgets/bgw.dart';
import 'package:flexiphones/shared_widgets/generalwidgets.dart';
import 'package:flexiphones/shared_widgets/input_field.dart';
import 'package:flexiphones/shared_widgets/smart_button.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:pinput/pinput.dart';
import 'package:provider/provider.dart';

/// Agent phone sign-in (doc §2). One screen, two ways: when a phone number
/// is typed the agent can choose "Text me a code" (default, no password) or
/// "Use password". Codes are 6 digits, last 10 minutes.
class AgentPhoneSignin extends StatefulWidget {
  const AgentPhoneSignin({super.key});

  @override
  State<AgentPhoneSignin> createState() => _AgentPhoneSigninState();
}

class _AgentPhoneSigninState extends State<AgentPhoneSignin> {
  final _formKey = GlobalKey<FormState>();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  bool _usePassword = false; // false = "Text me a code" (default)
  bool _showPass = false;
  bool _loading = false;

  @override
  void dispose() {
    _phone.dispose();
    _password.dispose();
    super.dispose();
  }

  String get _fullPhone => "0${_phone.text.trim()}";

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    final p = Provider.of<SharedProvider>(context, listen: false);
    setState(() => _loading = true);

    if (_usePassword) {
      final res = await p.phonePasswordLogin(context, _fullPhone, _password.text);
      if (!mounted) return;
      setState(() => _loading = false);
      if (!res.ok) {
        SnackbarHelper.danger(
          context: context,
          title: "Sign in failed",
          message: res.message,
        );
      }
      return;
    }

    // "Text me a code" → request a login code, then open the code screen.
    final res = await p.requestPhoneCode(_fullPhone, "login");
    if (!mounted) return;
    setState(() => _loading = false);
    if (!res.ok) {
      SnackbarHelper.danger(
        context: context,
        title: "Could not send code",
        message: res.message,
      );
      return;
    }
    final phone = _fullPhone;
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AgentPhoneCode(
          phone: phone,
          purpose: "login",
          info: res.message,
          initialResendIn: res.resendIn,
          onSubmit: (code) => p.phoneLogin(context, phone, code),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ch = Theme.of(context).colorScheme;
    final isPhone = _phone.text.trim().isValidPartnerLocalPhone;

    return GestureDetector(
      onTap: () => FocusScope.of(context).unfocus(),
      child: Scaffold(
        backgroundColor: ch.surface,
        body: Stack(
          children: [
            const Bgw(),
            SafeArea(
              child: ListView(
                padding: const EdgeInsets.all(24),
                children: [
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: Icon(Icons.arrow_back, color: ch.onSurfaceVariant),
                    padding: EdgeInsets.zero,
                    alignment: Alignment.centerLeft,
                  ),
                  const SizedBox(height: 6),
                  Center(
                    child: Image.asset(
                      AssetsHelper.signinImage,
                      height: 170,
                      fit: BoxFit.contain,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: Text(
                      "Agent sign in",
                      style:
                          ptstyle(size: 24, weight: 700, color: ch.onSurface),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Center(
                    child: Text(
                      "Enter your agent phone number to continue.",
                      textAlign: TextAlign.center,
                      style: ptstyle(
                          size: 12, weight: 300, color: ch.onSurfaceVariant),
                    ),
                  ),
                  const SizedBox(height: 26),
                  Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text("Phone",
                            style: ptstyle(
                                size: 11,
                                weight: 400,
                                color: ch.onSurfaceVariant)),
                        const SizedBox(height: 6),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              height: 50,
                              padding:
                                  const EdgeInsets.symmetric(horizontal: 12),
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                border: Border.all(
                                    color:
                                        ch.onSurfaceVariant.withOpacity(0.3)),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Text("🇬🇭 +233",
                                  style: ptstyle(
                                      size: 13,
                                      weight: 400,
                                      color: ch.onSurface)),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: OutlineInput(
                                controller: _phone,
                                enabled: !_loading,
                                label: "",
                                hintText: "24 555 0181",
                                maxLength: 9,
                                keyboardType: TextInputType.phone,
                                onchange: (_) => setState(() {}),
                                validator: (value) {
                                  if (value == null ||
                                      !value.isValidPartnerLocalPhone) {
                                    return "9 digits, excluding the first 0";
                                  }
                                  return null;
                                },
                              ),
                            ),
                          ],
                        ),
                        if (isPhone) ...[
                          const SizedBox(height: 16),
                          _ModeToggle(
                            usePassword: _usePassword,
                            onChanged: (v) => setState(() => _usePassword = v),
                          ),
                        ],
                        if (isPhone && _usePassword) ...[
                          const SizedBox(height: 16),
                          OutlineInput(
                            controller: _password,
                            enabled: !_loading,
                            label: "Password",
                            hintText: "Your password",
                            obscureText: !_showPass,
                            suffixIcon: IconButton(
                              onPressed: () =>
                                  setState(() => _showPass = !_showPass),
                              icon: Icon(_showPass
                                  ? Icons.visibility_off_outlined
                                  : Icons.visibility_outlined),
                            ),
                            validator: (value) {
                              if (_usePassword &&
                                  (value == null || value.isEmpty)) {
                                return "Enter your password";
                              }
                              return null;
                            },
                          ),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: _loading
                                  ? null
                                  : () => Navigator.of(context).push(
                                        MaterialPageRoute(
                                          builder: (_) => const AgentPhoneReset(),
                                        ),
                                      ),
                              child: Text("Forgot password?",
                                  style: ptstyle(
                                      size: 12,
                                      weight: 600,
                                      color: ch.primary)),
                            ),
                          ),
                        ],
                        const SizedBox(height: 24),
                        SizedBox(
                          height: 50,
                          width: double.infinity,
                          child: SmartButton(
                            enabled: !_loading,
                            loading: _loading,
                            onPressed: _submit,
                            child: Text(
                              _usePassword ? "Sign in" : "Text me a code",
                              style: ptstyle(size: 13, weight: 700),
                            ),
                          ),
                        ),
                        const SizedBox(height: 16),
                        Center(
                          child: TextButton(
                            onPressed: _loading
                                ? null
                                : () => Navigator.of(context).push(
                                      MaterialPageRoute(
                                        builder: (_) =>
                                            const AgentPhoneRegister(),
                                      ),
                                    ),
                            child: Text("New agent? Create an account",
                                style: ptstyle(
                                    size: 12,
                                    weight: 600,
                                    color: ch.primary)),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// "Text me a code" / "Use password" segmented switch (doc §2).
class _ModeToggle extends StatelessWidget {
  final bool usePassword;
  final ValueChanged<bool> onChanged;
  const _ModeToggle({required this.usePassword, required this.onChanged});

  @override
  Widget build(BuildContext context) {
    final ch = Theme.of(context).colorScheme;
    Widget seg(String label, bool selected, VoidCallback onTap) => Expanded(
          child: GestureDetector(
            onTap: onTap,
            child: Container(
              height: 40,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? ch.primary : Colors.transparent,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                label,
                style: ptstyle(
                  size: 12,
                  weight: 600,
                  color: selected ? ch.onPrimary : ch.onSurfaceVariant,
                ),
              ),
            ),
          ),
        );

    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: ch.surfaceContainerHighest.withOpacity(0.5),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: [
          seg("Text me a code", !usePassword, () => onChanged(false)),
          seg("Use password", usePassword, () => onChanged(true)),
        ],
      ),
    );
  }
}

/// Six-box code entry (doc §2). Digits only, SMS autofill, submits on the
/// sixth digit, shakes and clears on a bad code, with a resend countdown.
/// [onSubmit] does the actual verify call and returns ok + message.
class AgentPhoneCode extends StatefulWidget {
  final String phone; // 0XXXXXXXXX
  final String purpose; // login | register | reset
  final String info; // message from requestPhoneCode (where the code went)
  final int initialResendIn;
  final Future<({bool ok, String message})> Function(String code) onSubmit;

  const AgentPhoneCode({
    super.key,
    required this.phone,
    required this.purpose,
    required this.info,
    required this.initialResendIn,
    required this.onSubmit,
  });

  @override
  State<AgentPhoneCode> createState() => _AgentPhoneCodeState();
}

class _AgentPhoneCodeState extends State<AgentPhoneCode> {
  final _controller = TextEditingController();
  bool _loading = false;
  bool _error = false;
  int _resendIn = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startCountdown(widget.initialResendIn);
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _startCountdown(int seconds) {
    _timer?.cancel();
    if (seconds <= 0) {
      setState(() => _resendIn = 0);
      return;
    }
    setState(() => _resendIn = seconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return;
      if (_resendIn <= 1) {
        t.cancel();
        setState(() => _resendIn = 0);
      } else {
        setState(() => _resendIn--);
      }
    });
  }

  Future<void> _verify(String code) async {
    if (_loading) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = false;
    });
    final res = await widget.onSubmit(code);
    if (!mounted) return;
    setState(() => _loading = false);

    if (res.ok) {
      // login/register navigate themselves; reset returns here.
      if (widget.purpose == "reset") {
        SnackbarHelper.success(
          context: context,
          title: "Password changed",
          message: res.message,
        );
        Navigator.of(context)
          ..pop() // code
          ..pop(); // reset -> back to sign in
      }
      return;
    }
    // Bad code: shake, clear, show message.
    HapticFeedback.vibrate();
    setState(() => _error = true);
    _controller.clear();
    SnackbarHelper.danger(
      context: context,
      title: "That code didn't work",
      message: res.message,
    );
  }

  Future<void> _resend() async {
    final p = Provider.of<SharedProvider>(context, listen: false);
    setState(() => _loading = true);
    final res = await p.requestPhoneCode(widget.phone, widget.purpose);
    if (!mounted) return;
    setState(() => _loading = false);
    if (res.ok) {
      _controller.clear();
      _startCountdown(res.resendIn > 0 ? res.resendIn : 60);
      SnackbarHelper.success(
        context: context,
        title: "Code sent",
        message: res.message,
      );
    } else {
      SnackbarHelper.danger(
        context: context,
        title: "Could not resend",
        message: res.message,
      );
    }
  }

  String get _masked {
    final ph = widget.phone;
    if (ph.length < 7) return ph;
    return "${ph.substring(0, 3)}****${ph.substring(ph.length - 3)}";
  }

  @override
  Widget build(BuildContext context) {
    final ch = Theme.of(context).colorScheme;

    final base = PinTheme(
      width: 48,
      height: 56,
      textStyle: ptstyle(size: 20, weight: 700, color: ch.onSurface),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: ch.onSurfaceVariant.withOpacity(0.35)),
      ),
    );

    return Scaffold(
      backgroundColor: ch.surface,
      body: Stack(
        children: [
          const Bgw(),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: Icon(Icons.arrow_back, color: ch.onSurfaceVariant),
                  padding: EdgeInsets.zero,
                  alignment: Alignment.centerLeft,
                ),
                const SizedBox(height: 6),
                Center(
                  child: Image.asset(
                    AssetsHelper.otpImage,
                    height: 150,
                    fit: BoxFit.contain,
                  ),
                ),
                const SizedBox(height: 10),
                Center(
                  child: Text("Enter the code",
                      style: ptstyle(
                          size: 24, weight: 700, color: ch.onSurface)),
                ),
                const SizedBox(height: 6),
                Center(
                  child: Text(
                    widget.info.isNotEmpty
                        ? widget.info
                        : "We texted a 6-digit code to $_masked. It lasts 10 minutes.",
                    textAlign: TextAlign.center,
                    style: ptstyle(
                        size: 12, weight: 300, color: ch.onSurfaceVariant),
                  ),
                ),
                const SizedBox(height: 30),
                Center(
                  child: Pinput(
                    length: 6,
                    controller: _controller,
                    enabled: !_loading,
                    autofocus: true,
                    keyboardType: TextInputType.number,
                    closeKeyboardWhenCompleted: true,
                    defaultPinTheme: base,
                    focusedPinTheme: base.copyWith(
                      decoration: base.decoration!.copyWith(
                        border: Border.all(color: ch.primary, width: 2),
                      ),
                    ),
                    errorPinTheme: base.copyWith(
                      decoration: base.decoration!.copyWith(
                        border: Border.all(color: ch.error, width: 2),
                      ),
                    ),
                    forceErrorState: _error,
                    onCompleted: _verify,
                  ),
                ),
                const SizedBox(height: 28),
                SizedBox(
                  height: 48,
                  child: SmartButton(
                    enabled: !_loading && _controller.text.length == 6,
                    loading: _loading,
                    onPressed: () => _verify(_controller.text),
                    child: Text("Verify", style: ptstyle(size: 13, weight: 600)),
                  ),
                ),
                const SizedBox(height: 14),
                Center(
                  child: _resendIn > 0
                      ? Text("Send again in ${_resendIn}s",
                          style: ptstyle(
                              size: 12,
                              weight: 400,
                              color: ch.onSurfaceVariant))
                      : TextButton(
                          onPressed: _loading ? null : _resend,
                          child: Text("Send again",
                              style: ptstyle(
                                  size: 12,
                                  weight: 600,
                                  color: ch.primary)),
                        ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Create an agent account with a phone number only (doc §2). Collects the
/// details, requests a register code, then opens the code screen.
class AgentPhoneRegister extends StatefulWidget {
  const AgentPhoneRegister({super.key});

  @override
  State<AgentPhoneRegister> createState() => _AgentPhoneRegisterState();
}

class _AgentPhoneRegisterState extends State<AgentPhoneRegister> {
  final _formKey = GlobalKey<FormState>();
  final _phone = TextEditingController();
  final _name = TextEditingController();
  final _region = TextEditingController();
  final _address = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _showPass = false;
  bool _loading = false;

  @override
  void dispose() {
    for (final c in [_phone, _name, _region, _address, _password, _confirm]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _next() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    final p = Provider.of<SharedProvider>(context, listen: false);
    final phone = "0${_phone.text.trim()}";
    setState(() => _loading = true);
    final res = await p.requestPhoneCode(phone, "register");
    if (!mounted) return;
    setState(() => _loading = false);
    if (!res.ok) {
      SnackbarHelper.danger(
        context: context,
        title: "Could not send code",
        message: res.message,
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AgentPhoneCode(
          phone: phone,
          purpose: "register",
          info: res.message,
          initialResendIn: res.resendIn,
          onSubmit: (code) async {
            final r = await p.phoneRegister(
              context,
              phone: phone,
              code: code,
              name: _name.text.trim(),
              region: _region.text.trim(),
              address: _address.text.trim(),
              password: _password.text,
              passwordConfirmation: _confirm.text,
            );
            if (r.alreadyRegistered && mounted) {
              // Send them back to sign in.
              Navigator.of(context).popUntil((route) => route.isFirst);
            }
            return (ok: r.ok, message: r.message);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ch = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: ch.surface,
      body: Stack(
        children: [
          const Bgw(),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: Icon(Icons.arrow_back, color: ch.onSurfaceVariant),
                  padding: EdgeInsets.zero,
                  alignment: Alignment.centerLeft,
                ),
                const SizedBox(height: 10),
                Text("Create your account",
                    style:
                        ptstyle(size: 24, weight: 700, color: ch.onSurface)),
                const SizedBox(height: 6),
                Text("We'll text a 6-digit code to confirm your number.",
                    style: ptstyle(
                        size: 12, weight: 300, color: ch.onSurfaceVariant)),
                const SizedBox(height: 24),
                Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      OutlineInput(
                        controller: _name,
                        enabled: !_loading,
                        label: "Full name",
                        hintText: "eg: Kwame Adjei",
                        validator: (v) =>
                            (v == null || !v.isValidPartnerName)
                                ? "Letters and spaces only (min 2 characters)"
                                : null,
                      ),
                      const SizedBox(height: 16),
                      Text("Phone",
                          style: ptstyle(
                              size: 11,
                              weight: 400,
                              color: ch.onSurfaceVariant)),
                      const SizedBox(height: 6),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            height: 50,
                            padding:
                                const EdgeInsets.symmetric(horizontal: 12),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              border: Border.all(
                                  color:
                                      ch.onSurfaceVariant.withOpacity(0.3)),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text("🇬🇭 +233",
                                style: ptstyle(
                                    size: 13,
                                    weight: 400,
                                    color: ch.onSurface)),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlineInput(
                              controller: _phone,
                              enabled: !_loading,
                              label: "",
                              hintText: "24 555 0181",
                              maxLength: 9,
                              keyboardType: TextInputType.phone,
                              validator: (v) =>
                                  (v == null || !v.isValidPartnerLocalPhone)
                                      ? "9 digits, excluding the first 0"
                                      : null,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      OutlineInput(
                        controller: _region,
                        enabled: !_loading,
                        label: "Region",
                        hintText: "eg: Greater Accra",
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? "Please enter your region"
                            : null,
                      ),
                      const SizedBox(height: 16),
                      OutlineInput(
                        controller: _address,
                        enabled: !_loading,
                        label: "Address (optional)",
                        hintText: "eg: Adenta, Accra",
                      ),
                      const SizedBox(height: 16),
                      OutlineInput(
                        controller: _password,
                        enabled: !_loading,
                        label: "Password",
                        hintText: "Create a password",
                        obscureText: !_showPass,
                        suffixIcon: IconButton(
                          onPressed: () =>
                              setState(() => _showPass = !_showPass),
                          icon: Icon(_showPass
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined),
                        ),
                        validator: (v) =>
                            (v == null || !v.isValidPartnerPassword)
                                ? "Use 8+ characters with upper & lower case, a number and a symbol (e.g. @ # _)"
                                : null,
                      ),
                      const SizedBox(height: 16),
                      OutlineInput(
                        controller: _confirm,
                        enabled: !_loading,
                        label: "Confirm password",
                        hintText: "Repeat your password",
                        obscureText: !_showPass,
                        validator: (v) => v != _password.text
                            ? "Passwords do not match"
                            : null,
                      ),
                      const SizedBox(height: 28),
                      SizedBox(
                        height: 50,
                        width: double.infinity,
                        child: SmartButton(
                          enabled: !_loading,
                          loading: _loading,
                          onPressed: _next,
                          child: Text("Continue",
                              style: ptstyle(size: 13, weight: 700)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Reset an agent password by phone (doc §2). Collects the new password,
/// requests a reset code, then opens the code screen.
class AgentPhoneReset extends StatefulWidget {
  const AgentPhoneReset({super.key});

  @override
  State<AgentPhoneReset> createState() => _AgentPhoneResetState();
}

class _AgentPhoneResetState extends State<AgentPhoneReset> {
  final _formKey = GlobalKey<FormState>();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  bool _showPass = false;
  bool _loading = false;

  @override
  void dispose() {
    _phone.dispose();
    _password.dispose();
    _confirm.dispose();
    super.dispose();
  }

  Future<void> _next() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    final p = Provider.of<SharedProvider>(context, listen: false);
    final phone = "0${_phone.text.trim()}";
    setState(() => _loading = true);
    final res = await p.requestPhoneCode(phone, "reset");
    if (!mounted) return;
    setState(() => _loading = false);
    if (!res.ok) {
      SnackbarHelper.danger(
        context: context,
        title: "Could not send code",
        message: res.message,
      );
      return;
    }
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => AgentPhoneCode(
          phone: phone,
          purpose: "reset",
          info: res.message,
          initialResendIn: res.resendIn,
          onSubmit: (code) => p.phoneResetPassword(
            phone: phone,
            code: code,
            password: _password.text,
            passwordConfirmation: _confirm.text,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final ch = Theme.of(context).colorScheme;

    return Scaffold(
      backgroundColor: ch.surface,
      body: Stack(
        children: [
          const Bgw(),
          SafeArea(
            child: ListView(
              padding: const EdgeInsets.all(24),
              children: [
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: Icon(Icons.arrow_back, color: ch.onSurfaceVariant),
                  padding: EdgeInsets.zero,
                  alignment: Alignment.centerLeft,
                ),
                const SizedBox(height: 10),
                Text("Reset password",
                    style:
                        ptstyle(size: 24, weight: 700, color: ch.onSurface)),
                const SizedBox(height: 6),
                Text("Enter your number and a new password. We'll text a code.",
                    style: ptstyle(
                        size: 12, weight: 300, color: ch.onSurfaceVariant)),
                const SizedBox(height: 24),
                Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text("Phone",
                          style: ptstyle(
                              size: 11,
                              weight: 400,
                              color: ch.onSurfaceVariant)),
                      const SizedBox(height: 6),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            height: 50,
                            padding:
                                const EdgeInsets.symmetric(horizontal: 12),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              border: Border.all(
                                  color:
                                      ch.onSurfaceVariant.withOpacity(0.3)),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text("🇬🇭 +233",
                                style: ptstyle(
                                    size: 13,
                                    weight: 400,
                                    color: ch.onSurface)),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlineInput(
                              controller: _phone,
                              enabled: !_loading,
                              label: "",
                              hintText: "24 555 0181",
                              maxLength: 9,
                              keyboardType: TextInputType.phone,
                              validator: (v) =>
                                  (v == null || !v.isValidPartnerLocalPhone)
                                      ? "9 digits, excluding the first 0"
                                      : null,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      OutlineInput(
                        controller: _password,
                        enabled: !_loading,
                        label: "New password",
                        hintText: "Create a new password",
                        obscureText: !_showPass,
                        suffixIcon: IconButton(
                          onPressed: () =>
                              setState(() => _showPass = !_showPass),
                          icon: Icon(_showPass
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined),
                        ),
                        validator: (v) =>
                            (v == null || !v.isValidPartnerPassword)
                                ? "Use 8+ characters with upper & lower case, a number and a symbol (e.g. @ # _)"
                                : null,
                      ),
                      const SizedBox(height: 16),
                      OutlineInput(
                        controller: _confirm,
                        enabled: !_loading,
                        label: "Confirm new password",
                        hintText: "Repeat the new password",
                        obscureText: !_showPass,
                        validator: (v) => v != _password.text
                            ? "Passwords do not match"
                            : null,
                      ),
                      const SizedBox(height: 28),
                      SizedBox(
                        height: 50,
                        width: double.infinity,
                        child: SmartButton(
                          enabled: !_loading,
                          loading: _loading,
                          onPressed: _next,
                          child: Text("Continue",
                              style: ptstyle(size: 13, weight: 700)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
