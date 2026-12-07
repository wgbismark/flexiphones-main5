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

/// Customer phone sign-up / sign-in (doc "customer app: phone number
/// sign-up / sign-in"). One screen: type a number and either "Text me a
/// code" (default — new OR returning, the server decides) or "Use my
/// password". Codes are 5 digits, last 10 minutes.
class CustomerPhoneSignin extends StatefulWidget {
  const CustomerPhoneSignin({super.key});

  @override
  State<CustomerPhoneSignin> createState() => _CustomerPhoneSigninState();
}

class _CustomerPhoneSigninState extends State<CustomerPhoneSignin> {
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
    final phone = _fullPhone;
    setState(() => _loading = true);

    if (_usePassword) {
      final res = await p.customerPhonePasswordLogin(context, phone, _password.text);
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

    // "Text me a code" → request a code, then open the 5-digit code screen.
    final res = await p.requestCustomerPhoneCode(phone);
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
        builder: (_) => CustomerPhoneCode(
          phone: phone,
          info: res.message,
          initialResendIn: res.resendIn,
          onSubmit: (code) async {
            final v = await p.verifyCustomerPhone(context, phone, code);
            // New number → finish sign-up (replace the code screen).
            if (v.ok && v.code == "registration_required" && mounted) {
              Navigator.of(context).pushReplacement(
                MaterialPageRoute(
                  builder: (_) => CustomerPhoneRegister(
                    phone: phone,
                    registrationToken: v.registrationToken,
                    prefillName: v.name,
                    prefillAddress: v.address,
                  ),
                ),
              );
              return (ok: true, message: "");
            }
            // signed_in → the provider already opened the app.
            return (ok: v.ok, message: v.message);
          },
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
                      "Continue with phone",
                      style: ptstyle(size: 24, weight: 700, color: ch.onSurface),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Center(
                    child: Text(
                      "Enter your number. New here or returning, we'll take it from there.",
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
                                    color: ch.onSurfaceVariant.withOpacity(0.3)),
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
                                hintText: "24 123 4567",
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
                                          builder: (_) =>
                                              const CustomerPhoneReset(),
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

/// "Text me a code" / "Use my password" segmented switch.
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
          seg("Use my password", usePassword, () => onChanged(true)),
        ],
      ),
    );
  }
}

/// Five-box code entry. Digits only, SMS autofill, submits on the fifth
/// digit, shakes and clears on a bad code, with a resend countdown.
/// [onSubmit] does the verify/reset call and returns ok + message.
class CustomerPhoneCode extends StatefulWidget {
  final String phone; // 0XXXXXXXXX
  final String info; // message from send-code (where the code went)
  final int initialResendIn;
  final Future<({bool ok, String message})> Function(String code) onSubmit;

  const CustomerPhoneCode({
    super.key,
    required this.phone,
    required this.info,
    required this.initialResendIn,
    required this.onSubmit,
  });

  @override
  State<CustomerPhoneCode> createState() => _CustomerPhoneCodeState();
}

class _CustomerPhoneCodeState extends State<CustomerPhoneCode> {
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

    if (res.ok) return; // navigation handled by the caller / provider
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
    final res = await p.requestCustomerPhoneCode(widget.phone);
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
      width: 52,
      height: 58,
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
                      style:
                          ptstyle(size: 24, weight: 700, color: ch.onSurface)),
                ),
                const SizedBox(height: 6),
                Center(
                  child: Text(
                    widget.info.isNotEmpty
                        ? widget.info
                        : "We texted a 5-digit code to $_masked. It lasts 10 minutes.",
                    textAlign: TextAlign.center,
                    style: ptstyle(
                        size: 12, weight: 300, color: ch.onSurfaceVariant),
                  ),
                ),
                const SizedBox(height: 30),
                Center(
                  child: Pinput(
                    length: 5,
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
                    enabled: !_loading && _controller.text.length == 5,
                    loading: _loading,
                    onPressed: () => _verify(_controller.text),
                    child:
                        Text("Verify", style: ptstyle(size: 13, weight: 600)),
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
                                  size: 12, weight: 600, color: ch.primary)),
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

/// Finish signing up a new number (doc §3b). The number is already confirmed
/// (we hold a registration_token), so we never ask for the phone again.
class CustomerPhoneRegister extends StatefulWidget {
  final String phone;
  final String registrationToken;
  final String? prefillName;
  final String? prefillAddress;

  const CustomerPhoneRegister({
    super.key,
    required this.phone,
    required this.registrationToken,
    this.prefillName,
    this.prefillAddress,
  });

  @override
  State<CustomerPhoneRegister> createState() => _CustomerPhoneRegisterState();
}

class _CustomerPhoneRegisterState extends State<CustomerPhoneRegister> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _address;
  final _password = TextEditingController();
  final _confirm = TextEditingController();
  final _referral = TextEditingController();
  bool _wantPassword = false;
  bool _showPass = false;
  bool _loading = false;

  @override
  void initState() {
    super.initState();
    _name = TextEditingController(text: widget.prefillName ?? "");
    _address = TextEditingController(text: widget.prefillAddress ?? "");
  }

  @override
  void dispose() {
    for (final c in [_name, _address, _password, _confirm, _referral]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _finish() async {
    FocusScope.of(context).unfocus();
    if (!_formKey.currentState!.validate()) return;
    final p = Provider.of<SharedProvider>(context, listen: false);
    setState(() => _loading = true);
    final r = await p.customerPhoneRegister(
      context,
      phone: widget.phone,
      registrationToken: widget.registrationToken,
      name: _name.text.trim(),
      address: _address.text.trim(),
      password: _wantPassword ? _password.text : null,
      passwordConfirmation: _wantPassword ? _confirm.text : null,
      referralCode: _referral.text.trim(),
    );
    if (!mounted) return;
    setState(() => _loading = false);
    if (r.ok) return; // provider opened the app
    if (r.expired) {
      SnackbarHelper.danger(
        context: context,
        title: "Let's try again",
        message: r.message,
      );
      Navigator.of(context).popUntil((route) => route.isFirst);
      return;
    }
    if (r.alreadyRegistered) {
      SnackbarHelper.danger(
        context: context,
        title: "Already registered",
        message: r.message,
      );
      Navigator.of(context).popUntil((route) => route.isFirst);
      return;
    }
    SnackbarHelper.danger(
      context: context,
      title: "Could not finish",
      message: r.message,
    );
  }

  String _maskedPhone() {
    final ph = widget.phone;
    if (ph.length < 7) return ph;
    return "${ph.substring(0, 3)}****${ph.substring(ph.length - 3)}";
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
                Text("Finish signing up",
                    style: ptstyle(size: 24, weight: 700, color: ch.onSurface)),
                const SizedBox(height: 6),
                Text("Number ${_maskedPhone()} confirmed. Just a few details.",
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
                        hintText: "eg: Ama Mensah",
                        validator: (v) => (v == null || v.trim().length < 2)
                            ? "Please enter your name"
                            : null,
                      ),
                      const SizedBox(height: 16),
                      OutlineInput(
                        controller: _address,
                        enabled: !_loading,
                        label: "Address (optional)",
                        hintText: "eg: Accra",
                      ),
                      const SizedBox(height: 16),
                      OutlineInput(
                        controller: _referral,
                        enabled: !_loading,
                        label: "Referral code (optional)",
                        hintText: "Have a friend's code?",
                      ),
                      const SizedBox(height: 8),
                      SwitchListTile.adaptive(
                        contentPadding: EdgeInsets.zero,
                        value: _wantPassword,
                        onChanged: _loading
                            ? null
                            : (v) => setState(() => _wantPassword = v),
                        title: Text("Set a password",
                            style: ptstyle(
                                size: 13, weight: 600, color: ch.onSurface)),
                        subtitle: Text(
                            "Optional — you can always sign in with a code.",
                            style: ptstyle(
                                size: 11,
                                weight: 300,
                                color: ch.onSurfaceVariant)),
                      ),
                      if (_wantPassword) ...[
                        const SizedBox(height: 8),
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
                          validator: (v) {
                            if (!_wantPassword) return null;
                            return (v == null || !v.isValidPassword)
                                ? "8+ chars with upper & lower case, a number and a symbol"
                                : null;
                          },
                        ),
                        const SizedBox(height: 16),
                        OutlineInput(
                          controller: _confirm,
                          enabled: !_loading,
                          label: "Confirm password",
                          hintText: "Repeat your password",
                          obscureText: !_showPass,
                          validator: (v) {
                            if (!_wantPassword) return null;
                            return v != _password.text
                                ? "Passwords do not match"
                                : null;
                          },
                        ),
                      ],
                      const SizedBox(height: 28),
                      SizedBox(
                        height: 50,
                        width: double.infinity,
                        child: SmartButton(
                          enabled: !_loading,
                          loading: _loading,
                          onPressed: _finish,
                          child: Text("Create account",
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

/// Reset a customer password by phone (doc "Forgot password"). Collects the
/// new password, texts a code, then saves it — the reset signs them in.
class CustomerPhoneReset extends StatefulWidget {
  const CustomerPhoneReset({super.key});

  @override
  State<CustomerPhoneReset> createState() => _CustomerPhoneResetState();
}

class _CustomerPhoneResetState extends State<CustomerPhoneReset> {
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
    final res = await p.requestCustomerPhoneCode(phone);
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
        builder: (_) => CustomerPhoneCode(
          phone: phone,
          info: res.message,
          initialResendIn: res.resendIn,
          onSubmit: (code) => p.customerPhoneResetPassword(
            context,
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
                    style: ptstyle(size: 24, weight: 700, color: ch.onSurface)),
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
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              border: Border.all(
                                  color: ch.onSurfaceVariant.withOpacity(0.3)),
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
                              hintText: "24 123 4567",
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
                        validator: (v) => (v == null || !v.isValidPassword)
                            ? "8+ chars with upper & lower case, a number and a symbol"
                            : null,
                      ),
                      const SizedBox(height: 16),
                      OutlineInput(
                        controller: _confirm,
                        enabled: !_loading,
                        label: "Confirm new password",
                        hintText: "Repeat the new password",
                        obscureText: !_showPass,
                        validator: (v) =>
                            v != _password.text ? "Passwords do not match" : null,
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
