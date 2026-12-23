import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:get/get.dart';
import 'package:ishtopchi/controllers/api_controller.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:mask_text_input_formatter/mask_text_input_formatter.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../common/widgets/app_ui.dart';
import '../../../config/routes/app_routes.dart';
import '../../../controllers/funcController.dart';
import '../controllers/login_controller.dart';

const _localTestAuth = bool.fromEnvironment('ISHTOPCHI_LOCAL_TEST_AUTH');

/// Telefon kodi orqali kirish va roʻyxatdan oʻtish.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  LoginScreenState createState() => LoginScreenState();
}

class LoginScreenState extends State<LoginScreen> {
  final LoginController controller = Get.find<LoginController>();
  final ApiController apiController = Get.find<ApiController>();
  final FuncController funcController = Get.find<FuncController>();
  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _phoneFormatter = MaskTextInputFormatter(
    mask: '## ### ## ##',
    filter: {'#': RegExp(r'[0-9]')},
  );

  static const _terms = String.fromEnvironment('ISHTOPCHI_TERMS_URL');
  final _phoneFocus = FocusNode();
  bool _registerMode = false;
  bool _sendingCode = false;
  String? _codeError;

  @override
  void dispose() {
    _phoneFocus.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _sendCode() async {
    if (_sendingCode || controller.isLoading.value) return;
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _sendingCode = true);
    try {
      final sent = await apiController.generateOtp(
        _phoneFormatter.getUnmaskedText(),
      );
      if (mounted) {
        setState(
          () =>
              _codeError =
                  sent
                      ? null
                      : 'Kod yuborilmadi. Internet va telefon raqamini tekshirib, qayta urinib ko‘ring.',
        );
      }
    } finally {
      if (mounted) setState(() => _sendingCode = false);
    }
  }

  Future<void> _openPrivacy() async {
    final uri = Uri.parse('https://ishtopchi.uz/uz/privacy');
    await _document(uri);
  }

  Future<void> _document(Uri uri) async {
    try {
      if (uri.scheme == 'https' &&
          uri.host.isNotEmpty &&
          await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        return;
      }
    } catch (_) {}
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Hujjatni ochib bo‘lmadi.')));
    }
  }

  void _selectLanguage() {
    Get.bottomSheet<void>(
      SafeArea(
        child: Material(
          color: Theme.of(context).colorScheme.surface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: 12),
              Container(
                width: 38,
                height: 4,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.outlineVariant,
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              for (final (code, name) in [
                ('uz', 'O‘zbekcha'),
                ('ru', 'Русский'),
                ('en', 'English'),
              ])
                ListTile(
                  title: Text(name),
                  trailing:
                      code == Get.locale?.languageCode
                          ? Icon(
                            LucideIcons.check,
                            color: Theme.of(context).colorScheme.primary,
                          )
                          : null,
                  onTap: () {
                    funcController.saveLanguage(code);
                    Get.back();
                    setState(() {});
                  },
                ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
      isScrollControlled: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return AppScreen(
      showBack: false,
      child: LayoutBuilder(
        builder:
            (context, constraints) => SingleChildScrollView(
              physics: const ClampingScrollPhysics(),
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Stack(
                  children: [
                    Positioned(
                      top: -130,
                      left: -95,
                      child: Container(
                        width: 250,
                        height: 250,
                        decoration: BoxDecoration(
                          color: colors.primary.withValues(
                            alpha: isDark ? .16 : .08,
                          ),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    Positioned(
                      bottom: -170,
                      right: -100,
                      child: Container(
                        width: 290,
                        height: 290,
                        decoration: BoxDecoration(
                          color: colors.primary.withValues(
                            alpha: isDark ? .14 : .07,
                          ),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(24, 14, 24, 22),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Align(
                            alignment: Alignment.topRight,
                            child: _LanguageButton(onTap: _selectLanguage),
                          ),
                          const SizedBox(height: 14),
                          Center(
                            child: Column(
                              children: [
                                Container(
                                  width: 76,
                                  height: 76,
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(22),
                                    boxShadow: [
                                      BoxShadow(
                                        color: colors.primary.withValues(
                                          alpha: .23,
                                        ),
                                        blurRadius: 22,
                                        offset: const Offset(0, 9),
                                      ),
                                    ],
                                  ),
                                  clipBehavior: Clip.antiAlias,
                                  child: Image.asset(
                                    'assets/logo.jpg',
                                    fit: BoxFit.cover,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Text(
                                  'Ishtopchi'.tr,
                                  style: theme.textTheme.headlineMedium
                                      ?.copyWith(
                                        fontWeight: FontWeight.w800,
                                        letterSpacing: -.8,
                                      ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Ish topish va ish berish endilikda oson!'.tr,
                                  textAlign: TextAlign.center,
                                  style: theme.textTheme.bodyMedium?.copyWith(
                                    color: colors.onSurface.withValues(
                                      alpha: .65,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 26),
                          _ModeSwitch(
                            registerMode: _registerMode,
                            onChanged:
                                (value) =>
                                    setState(() => _registerMode = value),
                          ),
                          const SizedBox(height: 20),
                          Form(
                            key: _formKey,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  'Telefon raqam'.tr,
                                  style: theme.textTheme.labelLarge?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 8),
                                _buildPhoneField(context),
                                const SizedBox(height: 11),
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(
                                      LucideIcons.send,
                                      size: 15,
                                      color: colors.primary,
                                    ),
                                    const SizedBox(width: 7),
                                    Expanded(
                                      child: Text(
                                        _localTestAuth
                                            ? 'Lokal sinov kodi: 123456'
                                            : 'Tasdiqlash kodi Telegram orqali yuboriladi.'
                                                .tr,
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                              color: colors.onSurface
                                                  .withValues(alpha: .62),
                                            ),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 20),
                                AppButton(
                                  label:
                                      _sendingCode
                                          ? 'Kutilmoqda...'.tr
                                          : 'Kodni yuborish'.tr,
                                  leading: const Icon(LucideIcons.arrowRight),
                                  filled: true,
                                  loading: _sendingCode,
                                  onPressed: _sendingCode ? null : _sendCode,
                                ),
                                if (_codeError != null) ...[
                                  const SizedBox(height: 10),
                                  Text(
                                    _codeError!,
                                    style: TextStyle(color: colors.error),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 20),
                          Row(
                            children: [
                              Expanded(
                                child: Divider(color: colors.outlineVariant),
                              ),
                              Padding(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                ),
                                child: Text(
                                  'Yoki'.tr,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: colors.onSurface.withValues(
                                      alpha: .6,
                                    ),
                                  ),
                                ),
                              ),
                              Expanded(
                                child: Divider(color: colors.outlineVariant),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          _buildSocialButtons(),
                          Obx(() {
                            final message = controller.errorMessage.value;
                            if (message == null) return const SizedBox.shrink();
                            return Padding(
                              padding: const EdgeInsets.only(top: 10),
                              child: Text(
                                message,
                                style: TextStyle(color: colors.error),
                              ),
                            );
                          }),
                          const SizedBox(height: 22),
                          Text(
                            _registerMode
                                ? 'Raqamingiz tasdiqlangach, profil ma’lumotlarini to‘ldirasiz.'
                                    .tr
                                : 'Davom etish orqali maxfiylik siyosatiga rozilik bildirasiz.'
                                    .tr,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: colors.onSurface.withValues(alpha: .62),
                              height: 1.4,
                            ),
                          ),
                          ...[
                            const SizedBox(height: 3),
                            TextButton(
                              onPressed: _openPrivacy,
                              child: Text(
                                'Maxfiylik siyosati'.tr,
                                style: TextStyle(
                                  color: colors.primary,
                                  decoration: TextDecoration.underline,
                                ),
                              ),
                            ),
                          ],
                          if (_terms.isNotEmpty)
                            TextButton(
                              onPressed: () => _document(Uri.parse(_terms)),
                              child: Text('Foydalanish shartlari'.tr),
                            ),
                          const SizedBox(height: 4),
                          Center(
                            child: TextButton.icon(
                              onPressed: () => Get.offNamed(AppRoutes.main),
                              icon: const Icon(
                                LucideIcons.arrowRight,
                                size: 16,
                              ),
                              label: Text('Mehmon sifatida davom etish'.tr),
                              style: TextButton.styleFrom(
                                foregroundColor: colors.onSurface.withValues(
                                  alpha: .72,
                                ),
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
    );
  }

  Widget _buildPhoneField(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return TextFormField(
      controller: _phoneController,
      focusNode: _phoneFocus,
      keyboardType: TextInputType.phone,
      textInputAction: TextInputAction.done,
      inputFormatters: [_phoneFormatter],
      onFieldSubmitted: (_) => _sendCode(),
      decoration: InputDecoration(
        prefixIcon: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(width: 13),
            Icon(LucideIcons.phone, size: 19),
            SizedBox(width: 10),
            Text('+998', style: TextStyle(fontWeight: FontWeight.w700)),
            SizedBox(width: 14),
          ],
        ),
        hintText: '90 123 45 67',
        hintStyle: TextStyle(color: colors.onSurface.withValues(alpha: .4)),
      ),
      validator:
          (value) =>
              _phoneFormatter.getUnmaskedText().length == 9
                  ? null
                  : 'Telefon raqamini to‘liq kiriting'.tr,
    );
  }

  Widget _buildSocialButtons() {
    return Obx(() {
      final loading = controller.isLoading.value || _sendingCode;
      final buttons = <Widget>[
        _SocialButton(
          icon: const FaIcon(
            FontAwesomeIcons.telegram,
            color: Color(0xff159ddd),
            size: 22,
          ),
          label: 'Telegram',
          onTap:
              loading
                  ? null
                  : () {
                    if (_phoneFormatter.getUnmaskedText().length != 9) {
                      _phoneFocus.requestFocus();
                    } else {
                      _sendCode();
                    }
                  },
        ),
        _SocialButton(
          icon: const FaIcon(
            FontAwesomeIcons.google,
            size: 19,
            color: Color(0xFF4285F4),
          ),
          label: 'Google',
          onTap: loading ? null : _signInWithGoogle,
        ),
        if (!kIsWeb && Platform.isIOS)
          _SocialButton(
            icon: const FaIcon(FontAwesomeIcons.apple, size: 21),
            label: 'Apple',
            onTap: loading ? null : _signInWithApple,
          ),
      ];
      return Column(
        children: [
          Row(
            children: [
              Expanded(child: buttons.first),
              const SizedBox(width: 10),
              Expanded(child: buttons[1]),
            ],
          ),
          if (buttons.length > 2) ...[const SizedBox(height: 10), buttons.last],
        ],
      );
    });
  }

  void _showMobileSignInHint() {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Bu kirish usuli mobil ilovada ishlaydi.'.tr)),
    );
  }

  void _signInWithGoogle() {
    if (kIsWeb) {
      _showMobileSignInHint();
    } else {
      controller.signInWithGoogle();
    }
  }

  void _signInWithApple() {
    if (kIsWeb) {
      _showMobileSignInHint();
    } else if (Platform.isIOS) {
      controller.signInWithApple();
    }
  }
}

class _LanguageButton extends StatelessWidget {
  const _LanguageButton({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: const Icon(LucideIcons.globe2, size: 17),
      label: Text((Get.locale?.languageCode ?? 'uz').toUpperCase()),
      style: OutlinedButton.styleFrom(
        visualDensity: VisualDensity.compact,
        side: BorderSide(color: colors.outlineVariant),
        shape: const StadiumBorder(),
      ),
    );
  }
}

class _ModeSwitch extends StatelessWidget {
  const _ModeSwitch({required this.registerMode, required this.onChanged});
  final bool registerMode;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: colors.surfaceContainerHighest.withValues(alpha: .72),
        borderRadius: BorderRadius.circular(28),
      ),
      child: Row(
        children: [
          _modeButton(context, 'Kirish'.tr, false),
          _modeButton(context, 'Ro‘yxatdan o‘tish'.tr, true),
        ],
      ),
    );
  }

  Widget _modeButton(BuildContext context, String label, bool value) {
    final colors = Theme.of(context).colorScheme;
    final selected = registerMode == value;
    return Expanded(
      child: Material(
        color: selected ? colors.primary : Colors.transparent,
        borderRadius: BorderRadius.circular(25),
        child: InkWell(
          onTap: () => onChanged(value),
          borderRadius: BorderRadius.circular(25),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              label,
              textAlign: TextAlign.center,
              style: TextStyle(
                color: selected ? colors.onPrimary : colors.onSurface,
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _SocialButton extends StatelessWidget {
  const _SocialButton({
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final Widget icon;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return OutlinedButton(
      onPressed: onTap,
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 10),
        backgroundColor: colors.surface,
        elevation: 2,
        shadowColor: colors.primary.withValues(alpha: .14),
        minimumSize: const Size.fromHeight(48),
        side: BorderSide(color: colors.outlineVariant),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          icon,
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              label,
              style: TextStyle(
                color: colors.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
