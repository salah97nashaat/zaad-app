import 'package:flutter/material.dart';
import '../../core/l10n/app_strings.dart';
import '../../core/theme/app_theme.dart';
import '../../data/zad_repository.dart';
import '../../models/zad_models.dart';
import '../../services/location_service.dart';
import '../../state/app_controller.dart';
import '../../widgets/zad_common_widgets.dart';
import 'privacy_policy_screen.dart';

class AuthScreen extends StatefulWidget {
  final AppController controller;
  const AuthScreen({super.key, required this.controller});

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  bool _isRegister = false;
  UserRole _selectedRole = UserRole.beneficiary;
  String _countryCode = '+90';
  final _formKey = GlobalKey<FormState>();

  final _nameCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _districtCtrl = TextEditingController();
  final _restNameCtrl = TextEditingController();
  final _restAddrCtrl = TextEditingController();
  double? _restLat;
  double? _restLng;
  bool _detectingLoc = false;
  bool _obscurePassword = true;

  Future<void> _detectRestaurantLocation() async {
    final s = AppStrings.of(context);
    setState(() => _detectingLoc = true);
    try {
      final res = await LocationService.detectCurrentLocationAndAddress(
        lang: widget.controller.languageCode,
      );
      if (!mounted) return;
      setState(() {
        _restLat = res.lat;
        _restLng = res.lng;
        _districtCtrl.text = res.district;
        _restAddrCtrl.text = res.fullAddress;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(s.t('location_detected')),
          backgroundColor: ZadColors.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(friendlyError(e, s)),
          backgroundColor: ZadColors.danger,
        ),
      );
    } finally {
      if (mounted) setState(() => _detectingLoc = false);
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    _passwordCtrl.dispose();
    _districtCtrl.dispose();
    _restNameCtrl.dispose();
    _restAddrCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    final s = AppStrings.of(context);
    try {
      final rawPhone = _phoneCtrl.text.trim();
      final fullPhone =
          normalizePhoneNumber(rawPhone, countryCode: _countryCode);
      if (_isRegister) {
        await widget.controller.register(
          name: _nameCtrl.text,
          phone: fullPhone,
          password: _passwordCtrl.text,
          role: _selectedRole,
          district:
              _selectedRole == UserRole.donor ? _districtCtrl.text : '',
          restaurantName:
              _selectedRole == UserRole.donor ? _restNameCtrl.text : null,
          restaurantAddress:
              _selectedRole == UserRole.donor ? _restAddrCtrl.text : null,
          restaurantLat: _restLat,
          restaurantLng: _restLng,
        );
      } else {
        await widget.controller.login(fullPhone, _passwordCtrl.text);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(friendlyError(e, s)),
          backgroundColor: ZadColors.danger,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = AppStrings.of(context);

    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(14),
                        child: Image.asset(
                          'assets/images/zaad_logo.png',
                          width: 48,
                          height: 48,
                          fit: BoxFit.cover,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            s.t('app_name'),
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: ZadColors.primary,
                            ),
                          ),
                          Text(
                            s.t('app_tagline'),
                            style: const TextStyle(
                              fontSize: 11.5,
                              color: ZadColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  DropdownButton<String>(
                    value: widget.controller.languageCode,
                    underline: const SizedBox.shrink(),
                    items: const [
                      DropdownMenuItem(value: 'ar', child: Text('عربي')),
                      DropdownMenuItem(value: 'tr', child: Text('Türkçe')),
                      DropdownMenuItem(value: 'en', child: Text('English')),
                    ],
                    onChanged: (v) {
                      if (v != null) widget.controller.setLanguage(v);
                    },
                  ),
                ],
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  backgroundColor: ZadColors.surface,
                ),
                onPressed: widget.controller.enterGuestMode,
                icon: const Icon(Icons.explore_outlined),
                label: Text(s.t('browse_as_guest')),
              ),
              const SizedBox(height: 16),

              if (widget.controller.isDemoMode) ...[
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: ZadColors.primaryLight,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: ZadColors.primary.withValues(alpha: 0.25),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.bolt_rounded,
                              color: ZadColors.primary),
                          const SizedBox(width: 6),
                          Text(
                            s.t('quick_demo_title'),
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: ZadColors.primaryDark,
                              fontSize: 15,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        s.t('quick_demo_sub'),
                        style: const TextStyle(
                          fontSize: 12.5,
                          color: ZadColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _demoChip(
                            '🤲 ${s.t('role_beneficiary')}',
                            UserRole.beneficiary,
                          ),
                          _demoChip(
                            '🤝 ${s.t('role_proxy')}',
                            UserRole.proxy,
                          ),
                          _demoChip(
                            '🍽️ ${s.t('role_donor')}',
                            UserRole.donor,
                          ),
                          _demoChip(
                            '🛡️ ${s.t('role_admin')}',
                            UserRole.admin,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
              ],

              Card(
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: Form(
                    key: _formKey,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          _isRegister ? s.t('register') : s.t('login'),
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        const SizedBox(height: 14),
                        if (_isRegister) ...[
                          Text(
                            s.t('choose_role'),
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                            ),
                          ),
                          const SizedBox(height: 8),
                          _roleTile(
                            UserRole.beneficiary,
                            Icons.person_outline_rounded,
                            s.t('role_beneficiary'),
                            s.t('role_beneficiary_desc'),
                          ),
                          const SizedBox(height: 8),
                          _roleTile(
                            UserRole.proxy,
                            Icons.volunteer_activism_outlined,
                            s.t('role_proxy'),
                            s.t('role_proxy_desc'),
                          ),
                          const SizedBox(height: 8),
                          _roleTile(
                            UserRole.donor,
                            Icons.storefront_rounded,
                            s.t('role_donor'),
                            s.t('role_donor_desc'),
                          ),
                          const SizedBox(height: 14),
                          TextFormField(
                            controller: _nameCtrl,
                            decoration: InputDecoration(
                              labelText: s.t('full_name'),
                              prefixIcon: const Icon(Icons.badge_outlined),
                            ),
                            validator: (v) => (v == null || v.trim().isEmpty)
                                ? s.t('err_required')
                                : null,
                          ),
                          const SizedBox(height: 12),
                          if (_selectedRole == UserRole.donor) ...[
                            TextFormField(
                              controller: _restNameCtrl,
                              decoration: InputDecoration(
                                labelText: s.t('restaurant_name'),
                                prefixIcon:
                                    const Icon(Icons.restaurant_outlined),
                              ),
                              validator: (v) => (v == null || v.trim().isEmpty)
                                  ? s.t('err_required')
                                  : null,
                            ),
                            const SizedBox(height: 10),
                            ElevatedButton.icon(
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _restLat != null
                                    ? ZadColors.success
                                    : ZadColors.primaryDark,
                              ),
                              onPressed: _detectingLoc
                                  ? null
                                  : _detectRestaurantLocation,
                              icon: _detectingLoc
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : Icon(_restLat != null
                                      ? Icons.check_circle_rounded
                                      : Icons.my_location_rounded),
                              label: Text(_detectingLoc
                                  ? s.t('detecting_location')
                                  : _restLat != null
                                      ? s.t('location_saved_badge')
                                      : s.t('detect_restaurant_live_gps')),
                            ),
                            const SizedBox(height: 10),
                            TextFormField(
                              controller: _districtCtrl,
                              decoration: InputDecoration(
                                labelText: s.t('district'),
                                prefixIcon:
                                    const Icon(Icons.location_city_outlined),
                              ),
                              validator: (v) => (v == null || v.trim().isEmpty)
                                  ? s.t('err_required')
                                  : null,
                            ),
                            const SizedBox(height: 10),
                            TextFormField(
                              controller: _restAddrCtrl,
                              maxLines: 2,
                              decoration: InputDecoration(
                                labelText: s.t('restaurant_address'),
                                prefixIcon: const Icon(Icons.place_outlined),
                              ),
                              validator: (v) => (v == null || v.trim().isEmpty)
                                  ? s.t('err_required')
                                  : null,
                            ),
                            const SizedBox(height: 12),
                          ],
                        ],
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            SizedBox(
                              width: 96,
                              child: DropdownButtonFormField<String>(
                                initialValue: _countryCode,
                                decoration: const InputDecoration(
                                  contentPadding: EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 14),
                                ),
                                items: const [
                                  DropdownMenuItem(
                                      value: '+90', child: Text('+90')),
                                  DropdownMenuItem(
                                      value: '+963', child: Text('+963')),
                                  DropdownMenuItem(
                                      value: '+966', child: Text('+966')),
                                  DropdownMenuItem(
                                      value: '+962', child: Text('+962')),
                                  DropdownMenuItem(
                                      value: '+971', child: Text('+971')),
                                  DropdownMenuItem(
                                      value: '+20', child: Text('+20')),
                                  DropdownMenuItem(
                                      value: '+961', child: Text('+961')),
                                  DropdownMenuItem(
                                      value: '+964', child: Text('+964')),
                                ],
                                onChanged: (v) {
                                  if (v != null) {
                                    setState(() => _countryCode = v);
                                  }
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: TextFormField(
                                controller: _phoneCtrl,
                                keyboardType: TextInputType.phone,
                                decoration: InputDecoration(
                                  labelText: s.t('phone'),
                                  hintText: '5XX XXX XX XX',
                                  prefixIcon:
                                      const Icon(Icons.phone_outlined),
                                ),
                                validator: (v) {
                                  final ascii =
                                      arabicToAsciiDigits(v ?? '').trim();
                                  if (ascii.contains('@')) return null;
                                  final digits =
                                      ascii.replaceAll(RegExp(r'[^0-9]'), '');
                                  if (digits.length < 7) {
                                    return s.t('err_phone_short');
                                  }
                                  return null;
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        TextFormField(
                          controller: _passwordCtrl,
                          obscureText: _obscurePassword,
                          decoration: InputDecoration(
                            labelText: s.t('password'),
                            prefixIcon: const Icon(Icons.lock_outline),
                            suffixIcon: IconButton(
                              onPressed: () => setState(
                                () => _obscurePassword = !_obscurePassword,
                              ),
                              icon: Icon(
                                _obscurePassword
                                    ? Icons.visibility_outlined
                                    : Icons.visibility_off_outlined,
                              ),
                            ),
                          ),
                          validator: (v) => (v == null || v.length < 6)
                              ? s.t('err_password_short')
                              : null,
                        ),
                        if (!_isRegister)
                          Align(
                            alignment: AlignmentDirectional.centerEnd,
                            child: TextButton(
                              onPressed: () {
                                final raw = _phoneCtrl.text.trim();
                                final full = raw.isEmpty
                                    ? ''
                                    : normalizePhoneNumber(
                                        raw,
                                        countryCode: _countryCode,
                                      );
                                openAdminWhatsApp(
                                  context,
                                  widget.controller,
                                  customMessage:
                                      '${s.t('forgot_password_msg')} $full',
                                );
                              },
                              child: Text(
                                s.t('forgot_password'),
                                style: const TextStyle(fontSize: 12.5),
                              ),
                            ),
                          ),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          onPressed: widget.controller.busy ? null : _submit,
                          child: widget.controller.busy
                              ? const SizedBox(
                                  width: 22,
                                  height: 22,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2.2,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(
                                  _isRegister ? s.t('register') : s.t('login'),
                                ),
                        ),
                        const SizedBox(height: 10),
                        TextButton(
                          onPressed: () =>
                              setState(() => _isRegister = !_isRegister),
                          child: Text(
                            _isRegister
                                ? s.t('have_account')
                                : s.t('no_account'),
                          ),
                        ),
                        TextButton.icon(
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const PrivacyPolicyScreen(),
                            ),
                          ),
                          icon: const Icon(Icons.privacy_tip_outlined,
                              size: 16),
                          label: Text(
                            s.t('privacy_policy'),
                            style: const TextStyle(fontSize: 12.5),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _demoChip(String label, UserRole role) {
    return ActionChip(
      label: Text(
        label,
        style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 12.5),
      ),
      backgroundColor: Colors.white,
      side: const BorderSide(color: ZadColors.primary),
      onPressed: () => widget.controller.switchDemoRole(role),
    );
  }

  Widget _roleTile(
    UserRole role,
    IconData icon,
    String title,
    String subtitle,
  ) {
    final selected = _selectedRole == role;
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: () => setState(() => _selectedRole = role),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected ? ZadColors.primaryLight : ZadColors.background,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? ZadColors.primary : ZadColors.border,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              icon,
              color: selected ? ZadColors.primary : ZadColors.textSecondary,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: ZadColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              selected ? Icons.check_circle : Icons.circle_outlined,
              color: selected ? ZadColors.primary : ZadColors.border,
            ),
          ],
        ),
      ),
    );
  }
}
