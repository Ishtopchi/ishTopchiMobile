import 'package:dropdown_button2/dropdown_button2.dart';
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:ishtopchi/controllers/funcController.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_animations/flutter_map_animations.dart';
import 'package:latlong2/latlong.dart';
import 'package:mask_text_input_formatter/mask_text_input_formatter.dart';
import '../../../core/utils/breakpoints.dart';
import '../../../common/widgets/app_ui.dart';
import '../../../common/widgets/premium_components.dart';
import '../../../common/widgets/map_attribution.dart';
import '../../../common/widgets/not_logged.dart';
import '../../../common/widgets/success_notification.dart';
import '../../../config/theme/app_colors.dart';
import '../../../config/theme/app_dimensions.dart';
import '../../../config/theme/app_theme.dart';
import '../../../controllers/theme_controller.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/utils/salary_format.dart';
import '../controllers/ad_posting_controller.dart';

class AdPostingScreen extends StatefulWidget {
  const AdPostingScreen({super.key, this.initialPostType = 'JOB'});

  final String initialPostType;

  @override
  State<AdPostingScreen> createState() => _AdPostingScreenState();
}

class _AdTypeCard extends StatelessWidget {
  const _AdTypeCard({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.tint,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final Color tint;
  final bool selected;
  final bool enabled;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Opacity(
      opacity: enabled ? 1 : .58,
      child: Material(
        color: theme.cardTheme.color ?? colors.surfaceContainer,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: selected ? colors.primary : colors.outlineVariant,
                width: selected ? 1.5 : 1,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 46,
                  height: 46,
                  decoration: BoxDecoration(
                    color: tint.withValues(alpha: .12),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(icon, color: tint, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        subtitle,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: colors.onSurface.withValues(alpha: .62),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Icon(
                  selected ? LucideIcons.circleCheck : LucideIcons.circle,
                  color: selected ? colors.primary : colors.outline,
                  size: 21,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ReviewLine extends StatelessWidget {
  const _ReviewLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 16, color: colors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text(text, style: Theme.of(context).textTheme.bodyMedium),
          ),
        ],
      ),
    );
  }
}

class _AdPostingScreenState extends State<AdPostingScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  final AdPostingController controller = Get.find<AdPostingController>();
  final FuncController funcController = Get.find<FuncController>();
  final ThemeController themeController = Get.find<ThemeController>();
  late final AnimatedMapController _animatedMapController;
  late final Worker _submissionWorker;
  final _formKey = GlobalKey<FormState>();
  final _scrollController = ScrollController();
  final _jobTypeFieldKey = GlobalKey<FormFieldState>();

  // Har bir maydon uchun GlobalKey
  final _titleFieldKey = GlobalKey<FormFieldState>();
  final _contentFieldKey = GlobalKey<FormFieldState>();
  final _salaryFromFieldKey = GlobalKey<FormFieldState>();
  final _salaryToFieldKey = GlobalKey<FormFieldState>();
  final _categoryFieldKey = GlobalKey<FormFieldState>();
  final _otherSpecialtyFieldKey = GlobalKey<FormFieldState>();
  final _regionFieldKey = GlobalKey<FormFieldState>();
  final _districtFieldKey = GlobalKey<FormFieldState>();
  final _locationTitleFieldKey =
      GlobalKey<FormFieldState>(); // Yangi kalit manzil matn maydoni uchun
  final _locationFieldKey = GlobalKey<FormFieldState>(); // Xarita maydoni uchun
  final _phoneFieldKey = GlobalKey<FormFieldState>();
  final _emailFieldKey = GlobalKey<FormFieldState>();

  int _step = 0;
  bool _openingForm = false;
  bool _savingDraft = false;
  bool _mapTilesUnavailable = false;
  int _mapTileAttempt = 0;
  String? _reviewError;
  late String _selectedAdKind;
  String? _openedAdKind;
  Timer? _draftTimer;
  String? _lastDraftSnapshot;

  String get _draftSnapshot => [
    _selectedAdKind,
    controller.titleController.text,
    controller.contentController.text,
    controller.phoneNumberController.text,
    controller.emailController.text,
    controller.salaryFromController.text,
    controller.salaryToController.text,
    controller.selectedJobType.value,
    controller.selectedEmploymentType.value,
    controller.selectedRegionId.value,
    controller.selectedDistrictId.value,
    controller.selectedCategory.value,
    controller.selectedImage.value?.path,
    controller.servicePriceType.value,
    controller.serviceRadiusController.text,
    controller.serviceExperienceController.text,
    controller.serviceWorkHoursController.text,
    controller.locationTitleController.text,
    controller.latitudeController.text,
    controller.longitudeController.text,
    controller.otherSpecialtyController.text,
  ].join('|');

  Future<void> _autoSaveDraft() async {
    if (_savingDraft || controller.isSubmitting.value) return;
    if (controller.titleController.text.trim().isEmpty &&
        controller.contentController.text.trim().isEmpty &&
        controller.selectedImage.value == null)
      return;
    final snapshot = _draftSnapshot;
    if (snapshot == _lastDraftSnapshot) return;
    _savingDraft = true;
    try {
      await controller.saveDraft(_selectedAdKind);
      _lastDraftSnapshot = snapshot;
    } catch (_) {
      // The form stays editable; the next lifecycle save retries.
    } finally {
      _savingDraft = false;
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused) {
      unawaited(_autoSaveDraft());
    }
  }

  final phoneFormatter = MaskTextInputFormatter(
    mask: '+998 ## ### ## ##',
    filter: {"#": RegExp(r'[0-9]')},
    initialText: '+998 ',
  );

  final List<Map<String, String>> jobTypes = [
    {'value': '', 'title': 'Tanlang'.tr},
    {'value': 'FULL_TIME', 'title': 'To‘liq ish kuni'.tr},
    {'value': 'TEMPORARY', 'title': 'Vaqtinchalik ish'.tr},
    {'value': 'REMOTE', 'title': 'Masofaviy ish'.tr},
    {'value': 'DAILY', 'title': 'Kunlik ish'.tr},
    {'value': 'PROJECT_BASED', 'title': 'Loyihaviy asosda ish'.tr},
    {'value': 'INTERNSHIP', 'title': 'Amaliyot (stajirovka)'.tr},
  ];

  bool get _isRemoteAd => _selectedAdKind == 'REMOTE';
  bool get _isDailyAd => _selectedAdKind == 'DAILY';
  bool get _isServiceAd => _selectedAdKind == 'SERVICE';

  String get _jobFormTitle => switch (controller.selectedJobType.value) {
    'DAILY' => 'Kunlik ish ma’lumotlari',
    'REMOTE' => 'Masofaviy ish ma’lumotlari',
    'TEMPORARY' => 'Vaqtinchalik ish ma’lumotlari',
    'PROJECT_BASED' => 'Loyiha ishi ma’lumotlari',
    'INTERNSHIP' => 'Amaliyot ma’lumotlari',
    _ => 'Doimiy ish ma’lumotlari',
  };

  String get _jobFormHelp => switch (controller.selectedJobType.value) {
    'DAILY' =>
      'Bajariladigan ish, kunlar soni, kunlik haq va ish vaqtini ko‘rsating.',
    'REMOTE' => 'Masofadan bajariladigan vazifalar, muddat va to‘lovni yozing.',
    'TEMPORARY' => 'Ish muddati, vazifalar va vaqtinchalik shartlarni yozing.',
    'PROJECT_BASED' =>
      'Loyiha vazifalari, natija va topshirish muddatini yozing.',
    'INTERNSHIP' =>
      'Amaliyot davomiyligi, vazifalar va ustozlik shartlarini yozing.',
    _ => 'Vazifalar, talablar va ish sharoitlarini yozing.',
  };

  String get _jobTitleHint => switch (controller.selectedJobType.value) {
    'DAILY' => 'Masalan: 3 kunga yuk tashuvchi kerak',
    'REMOTE' => 'Masalan: Masofaviy grafik dizayner kerak',
    'TEMPORARY' => 'Masalan: 2 oyga sotuvchi kerak',
    'PROJECT_BASED' => 'Masalan: Veb-sayt yaratish loyihasi',
    'INTERNSHIP' => 'Masalan: Dasturchi amaliyotchisi kerak',
    _ => 'Masalan: Tajribali sotuvchi kerak',
  };

  final List<Map<String, String>> employmentTypes = [
    {'value': '', 'title': 'Tanlang'.tr},
    {'value': 'FULL_TIME', 'title': 'To‘liq stavka'.tr},
    {'value': 'PART_TIME', 'title': 'Yarim stavka'.tr},
    {'value': 'SHIFT_BASED', 'title': 'Smenali ish jadvali'.tr},
    {'value': 'FLEXIBLE', 'title': 'Moslashuvchan ish vaqti'.tr},
    {'value': 'REGULAR_SCHEDULE', 'title': 'Doimiy ish jadvali'.tr},
  ];

  String get _combinedWorkValue {
    final schedule = controller.selectedEmploymentType.value;
    final job = controller.selectedJobType.value;
    if (job == 'FULL_TIME' && schedule.isNotEmpty && schedule != 'FULL_TIME') {
      return 'SCHEDULE_$schedule';
    }
    return job;
  }

  List<Map<String, String>> get _combinedWorkOptions => [
    ...jobTypes,
    for (final item in employmentTypes)
      if (item['value'] != null &&
          item['value']!.isNotEmpty &&
          item['value'] != 'FULL_TIME')
        {'value': 'SCHEDULE_${item['value']}', 'title': item['title']!},
  ];

  String? _validatePhone(String? value) {
    if (value == null || value.isEmpty) {
      return 'Telefon raqami kiritilishi shart'.tr;
    }
    if (!value.startsWith('+998') ||
        !RegExp(
          r'^998[0-9]{9}$',
        ).hasMatch(value.replaceAll(RegExp(r'\D'), ''))) {
      return 'Telefon raqami +998 bilan boshlanishi va 9 ta raqamdan iborat bo‘lishi kerak'
          .tr;
    }
    return null;
  }

  String? _validatePriceFrom(String? value) {
    final digits = salaryDigits(value ?? '');
    if (digits.isEmpty) {
      return _isServiceAd && controller.servicePriceType.value == 'FIXED'
          ? 'Narxni kiriting'
          : null;
    }
    final amount = int.tryParse(digits);
    if (amount == null || amount <= 0) return 'Musbat narx kiriting';
    return null;
  }

  String? _validatePriceTo(String? value) {
    final digits = salaryDigits(value ?? '');
    if (digits.isEmpty) return null;
    final amount = int.tryParse(digits);
    if (amount == null || amount <= 0) return 'Musbat narx kiriting';
    final from = int.tryParse(
      salaryDigits(controller.salaryFromController.text),
    );
    if (from != null && amount < from)
      return 'Yuqori narx pastki narxdan kam bo‘lmasin';
    return null;
  }

  String? _validateEmail(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    return RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(value.trim())
        ? null
        : 'Email manzilini tekshiring';
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _selectedAdKind = widget.initialPostType;
    controller.selectedPostType.value = _selectedAdKind;
    _animatedMapController = AnimatedMapController(
      mapController: controller.mapController,
      vsync: this,
    );
    if (controller.phoneNumberController.text.isEmpty) {
      controller.phoneNumberController.text = '+998 ';
    }
    _draftTimer = Timer.periodic(
      const Duration(seconds: 20),
      (_) => unawaited(_autoSaveDraft()),
    );

    // Listen for submission success
    _submissionWorker = ever(controller.submissionSuccess, (bool success) {
      if (success && mounted) {
        // Show success notification
        SuccessNotificationOverlay.show(
          context,
          onDismiss: () {
            if (!mounted) return;
            setState(() {
              _step = 0;
              _reviewError = null;
            });
            if (widget.initialPostType == 'SERVICE') {
              // A service listing belongs to the provider management area.
              Get.back();
            } else {
              funcController.setBarIndex(0);
            }
          },
        );
        // Reset success state
        controller.submissionSuccess.value = false;
      }
    });
  }

  @override
  void dispose() {
    _draftTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_autoSaveDraft());
    _submissionWorker.dispose();
    controller.isMapReady.value = false;
    _animatedMapController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  void _moveMap(LatLng point, double zoom) {
    if (!mounted || _step != 1 || !controller.isMapReady.value) return;
    _animatedMapController.animateTo(
      dest: point,
      zoom: zoom,
      duration: const Duration(milliseconds: 900),
    );
  }

  // Xato maydoniga scroll qilish funksiyasi
  void _scrollToErrorField() {
    final List<GlobalKey<FormFieldState>> fieldKeys = [
      _titleFieldKey,
      _contentFieldKey,
      _salaryFromFieldKey,
      _salaryToFieldKey,
      _categoryFieldKey,
      _otherSpecialtyFieldKey,
      _regionFieldKey,
      _districtFieldKey,
      _jobTypeFieldKey,
      _locationTitleFieldKey,
      _locationFieldKey,
      _phoneFieldKey,
      _emailFieldKey,
    ];
    for (var key in fieldKeys) {
      if (key.currentState != null && !key.currentState!.isValid) {
        final context = key.currentContext;
        if (context != null) {
          Scrollable.ensureVisible(
            context,
            duration: const Duration(milliseconds: 500),
            curve: Curves.easeInOut,
          );
          break;
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: _step == 0,
    onPopInvokedWithResult: (didPop, _) {
      if (didPop || _step == 0) return;
      setState(() {
        controller.isMapReady.value = false;
        _step--;
      });
      unawaited(_autoSaveDraft());
    },
    child: Scaffold(
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        top: false,
        child: AppContentWidth(child: _buildBody(context)),
      ),
    ),
  );

  Widget _buildBody(BuildContext context) => Obx(() {
    if (!funcController.hasToken.value) {
      return NotLogged();
    }

    if (_step == 2) return _buildReview(context);
    return Column(
      children: [
        Expanded(
          child:
              _step == 0 ? _buildTypeSelection(context) : _buildForm(context),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_step == 1 && _reviewError != null)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Text(
                    _reviewError!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
                ),
              if (_step == 0)
                PremiumButton(
                  label: 'Davom etish'.tr,
                  icon: LucideIcons.arrowRight,
                  loading: _openingForm,
                  onPressed: _openingForm ? null : () => _openForm(),
                )
              else
                _buildSubmitButton(context),
            ],
          ),
        ),
      ],
    );
  });

  Widget _buildForm(BuildContext context) => SingleChildScrollView(
    controller: _scrollController,
    // "Joylashtirish" tugmasi pastki suzuvchi panel ostida qolmasin.
    padding: EdgeInsets.fromLTRB(
      AppDimensions.paddingMedium,
      AppDimensions.paddingMedium,
      AppDimensions.paddingMedium,
      AppDimensions.paddingMedium,
    ),
    child: Form(
      key: _formKey,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildWizardHeader(context),
          SizedBox(height: AppDimensions.paddingMedium),
          AppSectionLabel(
            text:
                (_isServiceAd ? 'Xizmat e’loni ma’lumotlari' : _jobFormTitle)
                    .tr,
          ),
          SizedBox(height: AppDimensions.paddingSmall),
          Text(
            (_isServiceAd
                    ? 'Xizmat turi, bajariladigan ishlar va xizmat hududini yozing.'
                    : _jobFormHelp)
                .tr,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
              color: Theme.of(
                context,
              ).colorScheme.onSurface.withValues(alpha: .62),
            ),
          ),
          Align(
            alignment: Alignment.centerRight,
            child: PremiumButton(
              kind: PremiumButtonKind.save,
              expand: false,
              loading: _savingDraft,
              onPressed:
                  _savingDraft
                      ? null
                      : () async {
                        setState(() => _savingDraft = true);
                        try {
                          await controller.saveDraft(_selectedAdKind);
                          if (!mounted) return;
                          Get.snackbar(
                            'Qoralama saqlandi'.tr,
                            'Keyin davom ettirishingiz mumkin'.tr,
                          );
                        } catch (_) {
                          if (!mounted) return;
                          Get.snackbar(
                            'Xatolik'.tr,
                            'Qoralamani saqlab bo‘lmadi'.tr,
                          );
                        } finally {
                          if (mounted) setState(() => _savingDraft = false);
                        }
                      },
              icon: LucideIcons.save,
              label: 'Qoralama saqlash'.tr,
            ),
          ),
          SizedBox(height: AppDimensions.paddingMedium),
          _buildImagePicker(context),
          SizedBox(height: AppDimensions.paddingMedium),
          _buildTextField(
            context,
            controller.titleController,
            '${'E’lon sarlavhasi'.tr} *'.tr,
            _isServiceAd ? 'Masalan: Uy tozalash xizmati'.tr : _jobTitleHint.tr,
            maxLines: 1,
            keyboardType: TextInputType.text,
            validator:
                (value) =>
                    value == null || value.trim().isEmpty
                        ? 'Sarlavha kiritilishi shart'.tr
                        : null,
            fieldKey: _titleFieldKey,
            prefixIcon:
                _isServiceAd
                    ? LucideIcons.wrench
                    : LucideIcons.briefcaseBusiness,
          ),
          SizedBox(height: AppDimensions.paddingMedium),
          _buildTextField(
            context,
            controller.contentController,
            _isServiceAd
                ? '${'Xizmat tavsifi'.tr} *'
                : '${'Tavsif, talablar va ish sharoitlari'.tr} *',
            _isServiceAd
                ? 'Xizmat mazmuni, shartlari va hududini yozing'.tr
                : _jobFormHelp.tr,
            maxLines: 4,
            keyboardType: TextInputType.multiline,
            validator:
                (value) =>
                    value == null || value.trim().isEmpty
                        ? 'Tavsif kiritilishi shart'.tr
                        : null,
            fieldKey: _contentFieldKey,
            prefixIcon: LucideIcons.fileText,
          ),
          SizedBox(height: AppDimensions.paddingMedium),
          if (_isServiceAd) ...[
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: controller.servicePriceType.value,
              decoration: InputDecoration(
                labelText: 'Narx turi'.tr,
                prefixIcon: const Icon(LucideIcons.wallet),
              ),
              items: [
                DropdownMenuItem(
                  value: 'NEGOTIABLE',
                  child: Text('Kelishiladi'.tr),
                ),
                DropdownMenuItem(
                  value: 'FIXED',
                  child: Text('Belgilangan narx'.tr),
                ),
              ],
              onChanged: (value) {
                if (value != null) {
                  setState(() => controller.servicePriceType.value = value);
                }
              },
            ),
            SizedBox(height: AppDimensions.paddingMedium),
          ],
          if (!_isServiceAd || controller.servicePriceType.value == 'FIXED')
            AppSectionLabel(
              text:
                  _isServiceAd
                      ? 'Narx oralig‘i'
                      : _isRemoteAd || _isDailyAd
                      ? 'To‘lov oralig‘i'
                      : 'Oylik oralig‘i',
            ),
          if (!_isServiceAd || controller.servicePriceType.value == 'FIXED')
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: _buildTextField(
                    context,
                    controller.salaryFromController,
                    'Dan'.tr,
                    '50000',
                    maxLines: 1,
                    keyboardType: TextInputType.number,
                    inputFormatters: const [SalaryInputFormatter()],
                    fieldKey: _salaryFromFieldKey,
                    validator: _validatePriceFrom,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildTextField(
                    context,
                    controller.salaryToController,
                    'Gacha'.tr,
                    '70000',
                    maxLines: 1,
                    keyboardType: TextInputType.number,
                    inputFormatters: const [SalaryInputFormatter()],
                    fieldKey: _salaryToFieldKey,
                    validator: _validatePriceTo,
                  ),
                ),
              ],
            ),
          SizedBox(height: AppDimensions.paddingMedium),
          if (_selectedAdKind == 'SERVICE') ...[
            LayoutBuilder(
              builder: (context, constraints) {
                final fieldWidth =
                    constraints.maxWidth < 390
                        ? constraints.maxWidth
                        : (constraints.maxWidth - AppDimensions.paddingMedium) /
                            2;
                return Wrap(
                  spacing: AppDimensions.paddingMedium,
                  runSpacing: AppDimensions.paddingMedium,
                  children: [
                    SizedBox(
                      width: fieldWidth,
                      child: _buildTextField(
                        context,
                        controller.serviceRadiusController,
                        'Xizmat masofasi (km)'.tr,
                        'Masalan, 20'.tr,
                        maxLines: 1,
                        keyboardType: TextInputType.number,
                        prefixIcon: LucideIcons.route,
                      ),
                    ),
                    SizedBox(
                      width: fieldWidth,
                      child: _buildTextField(
                        context,
                        controller.serviceExperienceController,
                        'Tajriba (yil)'.tr,
                        'Masalan, 5'.tr,
                        maxLines: 1,
                        keyboardType: TextInputType.number,
                        prefixIcon: LucideIcons.award,
                      ),
                    ),
                  ],
                );
              },
            ),
            SizedBox(height: AppDimensions.paddingMedium),
            _buildTextField(
              context,
              controller.serviceWorkHoursController,
              'Ish vaqti'.tr,
              'Masalan, 09:00–18:00'.tr,
              maxLines: 1,
              prefixIcon: LucideIcons.clock,
            ),
            SizedBox(height: AppDimensions.paddingMedium),
          ],
          _buildDropdownField<int>(
            context,
            '${'Kategoriya'.tr} *',
            controller.categories,
            controller.selectedCategory,
            LucideIcons.briefcase,
            (value) {
              controller.selectedCategory.value = value;
              if (value != AdPostingController.otherSpecialtyId) {
                controller.otherSpecialtyController.clear();
              }
            },
            validator:
                (value) =>
                    value == null ||
                            (value == AdPostingController.otherSpecialtyId &&
                                controller.otherSpecialtyController.text
                                    .trim()
                                    .isEmpty)
                        ? 'Mutaxassislikni tanlang yoki kiriting'.tr
                        : null,
            isInt: true,
            fieldKey: _categoryFieldKey,
          ),
          Obx(() {
            if (!controller.isOtherSpecialtySelected) {
              return const SizedBox.shrink();
            }
            return Padding(
              padding: EdgeInsets.only(top: AppDimensions.paddingMedium),
              child: _buildTextField(
                context,
                controller.otherSpecialtyController,
                'Mutaxassislik nomini kiriting'.tr,
                'Masalan, Konditsioner ustasi'.tr,
                maxLines: 1,
                validator:
                    (value) =>
                        value == null || value.trim().isEmpty
                            ? 'Mutaxassislik nomini kiriting'.tr
                            : null,
                fieldKey: _otherSpecialtyFieldKey,
                prefixIcon: LucideIcons.tag,
              ),
            );
          }),
          SizedBox(height: AppDimensions.paddingMedium),
          _buildDropdownField<String>(
            context,
            '${'Viloyat'.tr} *',
            controller.regions,
            controller.selectedRegionId,
            LucideIcons.map,
            (value) {
              controller.selectedRegionId.value = value;
              if (value != null) {
                controller.loadDistricts(int.parse(value));
              } else {
                controller.districts.value = [
                  {'id': '0', 'name': 'Tanlang'.tr},
                ];
                controller.selectedDistrictId.value = null;
              }
            },
            validator:
                (value) => value == null ? 'Viloyat tanlanishi shart'.tr : null,
            fieldKey: _regionFieldKey,
          ),
          SizedBox(height: AppDimensions.paddingMedium),
          Obx(
            () =>
                controller.isLoadingDistricts.value
                    ? SizedBox(
                      height: AppDimensions.buttonHeight,
                      child: Center(
                        child: CircularProgressIndicator(
                          color: AppColors.iconColor,
                          strokeWidth: 2,
                        ),
                      ),
                    )
                    : _buildDropdownField<String>(
                      context,
                      '${'Tuman'.tr} *',
                      controller.districts,
                      controller.selectedDistrictId,
                      LucideIcons.mapPin,
                      (value) => controller.selectedDistrictId.value = value,
                      validator:
                          (value) =>
                              value == null
                                  ? 'Tuman tanlanishi shart'.tr
                                  : null,
                      fieldKey: _districtFieldKey,
                    ),
          ),
          SizedBox(height: AppDimensions.paddingMedium),
          _buildTextField(
            context,
            controller.locationTitleController,
            'Manzil'.tr,
            'Masalan: Office Building'.tr,
            maxLines: 1,
            keyboardType: TextInputType.text,
            fieldKey: _locationTitleFieldKey,
            textInputAction: TextInputAction.next,
            prefixIcon: LucideIcons.mapPin,
          ),
          SizedBox(height: AppDimensions.paddingMedium),
          if (!_isServiceAd)
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: Theme.of(context).colorScheme.outlineVariant,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AppSectionLabel(text: 'Ish turi va jadvali'),
                  const SizedBox(height: 10),
                  if (_selectedAdKind == 'JOB')
                    _buildDropdownJobType<String>(
                      context,
                      'Ish turi va jadvali'.tr,
                      _combinedWorkOptions,
                      Rx<String?>(_combinedWorkValue),
                      LucideIcons.briefcase,
                      (value) => setState(() {
                        if (value != null && value.startsWith('SCHEDULE_')) {
                          controller.selectedJobType.value = 'FULL_TIME';
                          controller.selectedEmploymentType.value = value
                              .substring('SCHEDULE_'.length);
                        } else {
                          controller.selectedJobType.value = value ?? '';
                          controller.selectedEmploymentType.value =
                              value == 'FULL_TIME' ? 'FULL_TIME' : '';
                        }
                      }),
                      fieldKey: _jobTypeFieldKey,
                      validator:
                          (value) =>
                              value == null || value.isEmpty
                                  ? 'Ish turini tanlang'
                                  : null,
                    )
                  else
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        _isDailyAd
                            ? LucideIcons.calendarDays
                            : LucideIcons.laptop,
                      ),
                      title: Text(
                        _isDailyAd
                            ? 'Kunlik ish e’loni'.tr
                            : 'Masofaviy ish e’loni'.tr,
                      ),
                    ),
                  if (_selectedAdKind != 'JOB') ...[
                    const SizedBox(height: 12),
                    _buildDropdownJobType<String>(
                      context,
                      'Ish jadvali'.tr,
                      employmentTypes,
                      controller.selectedEmploymentType,
                      LucideIcons.clock,
                      (value) =>
                          controller.selectedEmploymentType.value = value ?? '',
                    ),
                  ],
                ],
              ),
            ),
          SizedBox(height: AppDimensions.paddingMedium),
          _buildMapPicker(context),
          SizedBox(height: AppDimensions.paddingMedium),
          _buildTextField(
            context,
            controller.phoneNumberController,
            '${'Telefon raqami'.tr} *',
            '+998 99 534 03 13',
            maxLines: 1,
            keyboardType: TextInputType.phone,
            inputFormatters: [phoneFormatter],
            validator: _validatePhone,
            fieldKey: _phoneFieldKey,
            textInputAction: TextInputAction.next,
            prefixIcon: LucideIcons.phone,
          ),
          SizedBox(height: AppDimensions.paddingMedium),
          _buildTextField(
            context,
            controller.emailController,
            'Email'.tr,
            'torex.amaki@gmail.com',
            maxLines: 1,
            keyboardType: TextInputType.emailAddress,
            fieldKey: _emailFieldKey,
            validator: _validateEmail,
            prefixIcon: LucideIcons.mail,
          ),
        ],
      ),
    ),
  );

  Widget _buildWizardHeader(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            IconButton(
              tooltip: 'Orqaga'.tr,
              onPressed:
                  () => setState(() {
                    controller.isMapReady.value = false;
                    _step = 0;
                  }),
              icon: const Icon(LucideIcons.arrowLeft),
            ),
            Expanded(
              child: Text(
                'Ma’lumotlarni to‘ldirish'.tr,
                style: theme.textTheme.titleLarge?.copyWith(
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
            Text(
              '2 / 3',
              style: theme.textTheme.labelLarge?.copyWith(
                color: colors.primary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        ClipRRect(
          borderRadius: BorderRadius.circular(20),
          child: const LinearProgressIndicator(value: 2 / 3, minHeight: 5),
        ),
        const SizedBox(height: 8),
        Text(
          'Ma’lumotlarni to‘ldiring'.tr,
          style: theme.textTheme.bodySmall?.copyWith(
            color: colors.onSurface.withValues(alpha: .6),
          ),
        ),
      ],
    );
  }

  Widget _buildTypeSelection(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final types = <
      ({
        String id,
        String title,
        String subtitle,
        IconData icon,
        Color color,
        bool enabled,
      })
    >[
      (
        id: 'JOB',
        title: 'Ish e’loni',
        subtitle: 'Doimiy yoki vaqtinchalik xodim qidiring',
        icon: LucideIcons.briefcaseBusiness,
        color: colors.primary,
        enabled: true,
      ),
      (
        id: 'DAILY',
        title: 'Kunlik ish e’loni',
        subtitle: '1–7 kunlik qisqa muddatli ishlar',
        icon: LucideIcons.calendarDays,
        color: const Color(0xFFE7A12B),
        enabled: true,
      ),
      (
        id: 'REMOTE',
        title: 'Masofaviy ish',
        subtitle: 'Uydan bajariladigan frilanser va onlayn ishlar',
        icon: LucideIcons.laptop,
        color: const Color(0xFF8056D9),
        enabled: true,
      ),
      (
        id: 'SERVICE',
        title: 'Xizmat e’loni',
        subtitle: 'Xizmatlarni taklif qilish',
        icon: LucideIcons.wrench,
        color: const Color(0xFF159B8C),
        enabled: true,
      ),
      (
        id: 'OTHER',
        title: 'Boshqa e’lon',
        subtitle: 'Boshqa turdagi e’lonlar',
        icon: LucideIcons.ellipsis,
        color: const Color(0xFF8056D9),
        enabled: false,
      ),
    ];
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _buildProgress(context, 0),
            const SizedBox(height: 22),
            Text(
              'Nima e’lon bermoqchisiz?'.tr,
              style: theme.textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
              ),
            ),
            const SizedBox(height: 5),
            Text(
              'E’lon turini tanlang'.tr,
              style: theme.textTheme.bodyMedium?.copyWith(
                color: colors.onSurface.withValues(alpha: .62),
              ),
            ),
            const SizedBox(height: 18),
            if (controller.hasSavedDraft) ...[
              OutlinedButton.icon(
                onPressed: _openingForm ? null : () => _openForm(restore: true),
                icon: const Icon(LucideIcons.fileClock),
                label: Text('Qoralamani davom ettirish'.tr),
              ),
              const SizedBox(height: 12),
            ],
            for (final item in types.where(
              (item) =>
                  item.id != 'SERVICE' || widget.initialPostType == 'SERVICE',
            )) ...[
              _AdTypeCard(
                title: item.title.tr,
                subtitle:
                    item.enabled
                        ? item.subtitle.tr
                        : '${item.subtitle.tr} · ${'Hozircha mavjud emas'.tr}',
                icon: item.icon,
                tint: item.color,
                selected: item.enabled && _selectedAdKind == item.id,
                enabled: item.enabled,
                onTap:
                    item.enabled && !_openingForm
                        ? () => setState(() => _selectedAdKind = item.id)
                        : null,
              ),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
  }

  Future<void> _openForm({bool restore = false}) async {
    if (_openingForm) return;
    setState(() => _openingForm = true);
    try {
      if (controller.regions.isEmpty) await controller.loadRegions();
      if (restore) {
        final kind = await controller.restoreDraft();
        if (kind == null) throw StateError('Draft missing');
        if (!mounted) return;
        _selectedAdKind = kind;
        final formatted = phoneFormatter.formatEditUpdate(
          TextEditingValue.empty,
          TextEditingValue(text: controller.phoneNumberController.text),
        );
        controller.phoneNumberController.value = formatted;
        _openedAdKind = kind;
      } else {
        final sameKind = _openedAdKind == _selectedAdKind;
        controller.selectedPostType.value = _isServiceAd ? 'SERVICE' : 'JOB';
        if (!sameKind) {
          controller.selectedJobType.value = switch (_selectedAdKind) {
            'SERVICE' => '',
            'DAILY' => 'DAILY',
            'REMOTE' => 'REMOTE',
            _ => 'FULL_TIME',
          };
          controller.selectedEmploymentType.value = '';
          controller.otherSpecialtyController.clear();
          await controller.loadCategories(
            categoryType: controller.selectedPostType.value,
            jobKind: _selectedAdKind,
          );
          _openedAdKind = _selectedAdKind;
        }
      }
      if (mounted) {
        setState(() {
          _reviewError = null;
          _step = 1;
        });
      }
    } catch (_) {
      if (!mounted) return;
      Get.snackbar(
        'Xatolik'.tr,
        (restore ? 'Qoralamani ochib bo‘lmadi' : 'Ma’lumotlar yuklanmadi').tr,
      );
    } finally {
      if (mounted) setState(() => _openingForm = false);
    }
  }

  Widget _buildProgress(BuildContext context, int current) {
    final colors = Theme.of(context).colorScheme;
    final titles = ['E’lon turi'.tr, 'Ma’lumotlar'.tr, 'Ko‘rib chiqish'.tr];
    return Row(
      children: [
        for (var i = 0; i < titles.length; i++) ...[
          Expanded(
            child: Column(
              children: [
                Container(
                  width: 28,
                  height: 28,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color:
                        i <= current
                            ? colors.primary
                            : colors.surfaceContainerHighest,
                    shape: BoxShape.circle,
                  ),
                  child:
                      i < current
                          ? Icon(
                            LucideIcons.check,
                            size: 15,
                            color: colors.onPrimary,
                          )
                          : Text(
                            '${i + 1}',
                            style: TextStyle(
                              color:
                                  i == current
                                      ? colors.onPrimary
                                      : colors.onSurface,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                ),
                const SizedBox(height: 5),
                Text(
                  titles[i],
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color:
                        i <= current
                            ? colors.primary
                            : colors.onSurface.withValues(alpha: .5),
                  ),
                ),
              ],
            ),
          ),
          if (i < titles.length - 1)
            Expanded(
              child: Container(
                height: 2,
                margin: const EdgeInsets.only(bottom: 18),
                color: i < current ? colors.primary : colors.outlineVariant,
              ),
            ),
        ],
      ],
    );
  }

  Widget _buildReview(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final categoryName = controller.selectedSpecialtyName;
    String? districtName;
    for (final district in controller.districts) {
      if (district['id'].toString() == controller.selectedDistrictId.value) {
        districtName = district['name']?.toString();
        break;
      }
    }
    final salary =
        _isServiceAd && controller.servicePriceType.value == 'NEGOTIABLE'
            ? ''
            : [
              controller.salaryFromController.text,
              controller.salaryToController.text,
            ].where((value) => value.isNotEmpty).join(' – ');
    final selectedJobLabel =
        jobTypes
            .where((item) => item['value'] == controller.selectedJobType.value)
            .map((item) => item['title'])
            .firstOrNull;
    final selectedScheduleLabel =
        employmentTypes
            .where(
              (item) =>
                  item['value'] == controller.selectedEmploymentType.value,
            )
            .map((item) => item['title'])
            .firstOrNull;
    final qualityTips = <String>[
      if (controller.titleController.text.trim().length < 15)
        'Sarlavhani aniqroq yozing (kamida 15 belgi).',
      if (controller.contentController.text.trim().length < 100)
        'Vazifalar, talablar va sharoitlarni batafsil yozing.',
      if (controller.selectedImage.value == null) 'E’longa mos surat qo‘shing.',
      if (salary.isEmpty && !_isServiceAd) 'To‘lov yoki maoshni ko‘rsating.',
    ];
    return SafeArea(
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
              children: [
                _buildProgress(context, 2),
                const SizedBox(height: 22),
                Text(
                  'E’lonni ko‘rib chiqing'.tr,
                  style: theme.textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: theme.cardTheme.color ?? colors.surfaceContainer,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: colors.outlineVariant.withValues(alpha: .65),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (controller.selectedImage.value != null) ...[
                        ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: _selectedImageWidget(
                            controller.selectedImage.value!,
                            height: 150,
                            width: double.infinity,
                          ),
                        ),
                        const SizedBox(height: 14),
                      ],
                      Row(
                        children: [
                          Icon(
                            _isServiceAd
                                ? LucideIcons.wrench
                                : LucideIcons.briefcaseBusiness,
                            color: colors.primary,
                          ),
                          const SizedBox(width: 9),
                          Expanded(
                            child: Text(
                              controller.titleController.text,
                              style: theme.textTheme.titleLarge?.copyWith(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (categoryName != null)
                        _ReviewLine(
                          icon: LucideIcons.layers,
                          text: categoryName,
                        ),
                      if (districtName != null)
                        _ReviewLine(
                          icon: LucideIcons.mapPin,
                          text: districtName,
                        ),
                      if (!_isServiceAd && selectedJobLabel != null)
                        _ReviewLine(
                          icon: LucideIcons.briefcase,
                          text: selectedJobLabel,
                        ),
                      if (!_isServiceAd &&
                          controller.selectedEmploymentType.value.isNotEmpty &&
                          selectedScheduleLabel != null)
                        _ReviewLine(
                          icon: LucideIcons.clock,
                          text: selectedScheduleLabel,
                        ),
                      if (_isServiceAd &&
                          controller.servicePriceType.value == 'NEGOTIABLE')
                        const _ReviewLine(
                          icon: LucideIcons.wallet,
                          text: 'Narx kelishiladi',
                        ),
                      if (salary.isNotEmpty)
                        _ReviewLine(
                          icon: LucideIcons.banknote,
                          text:
                              '${_isServiceAd
                                  ? 'Narx'
                                  : _isRemoteAd || _isDailyAd
                                  ? 'To‘lov'
                                  : 'Oylik'}: $salary UZS',
                        ),
                      if (controller.phoneNumberController.text.isNotEmpty)
                        _ReviewLine(
                          icon: LucideIcons.phone,
                          text: controller.phoneNumberController.text,
                        ),
                      if (_isServiceAd &&
                          controller.serviceWorkHoursController.text
                              .trim()
                              .isNotEmpty)
                        _ReviewLine(
                          icon: LucideIcons.clock,
                          text:
                              controller.serviceWorkHoursController.text.trim(),
                        ),
                      const Divider(height: 24),
                      Text(
                        (_selectedAdKind == 'SERVICE'
                                ? 'Xizmat haqida'
                                : 'Talablar va ish sharoitlari')
                            .tr,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        controller.contentController.text,
                        style: theme.textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'E’lon sifati',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          qualityTips.isEmpty
                              ? 'E’lon ma’lumotlari yetarlicha to‘ldirilgan.'
                              : 'Ko‘proq murojaat olish uchun:',
                        ),
                        ...qualityTips.map(
                          (tip) => Padding(
                            padding: const EdgeInsets.only(top: 5),
                            child: Text('• $tip'),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: Obx(
              () => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (controller.submissionError.value.isNotEmpty) ...[
                    Text(
                      controller.submissionError.value,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                    const SizedBox(height: 8),
                  ],
                  Row(
                    children: [
                      PremiumButton(
                        kind: PremiumButtonKind.secondary,
                        expand: false,
                        onPressed:
                            controller.isSubmitting.value
                                ? null
                                : () => setState(() => _step = 1),
                        icon: LucideIcons.arrowLeft,
                        label: 'Ortga'.tr,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: PremiumButton(
                          label: 'E’lonni joylash'.tr,
                          icon: LucideIcons.send,
                          loading: controller.isSubmitting.value,
                          onPressed:
                              controller.isSubmitting.value
                                  ? null
                                  : controller.submitAd,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDropdownJobType<T>(
    BuildContext context,
    String label,
    List<dynamic> items,
    Rx<T?> selectedValue,
    IconData icon,
    Function(T?) onChanged, {
    String? Function(T?)? validator,
    bool isInt = false,
    GlobalKey<FormFieldState>? fieldKey,
  }) => DropdownButtonFormField2<T>(
    key: fieldKey,
    value: selectedValue.value,
    isExpanded: true,
    validator: validator,
    decoration: InputDecoration(
      prefixIcon: Icon(icon, size: 18),
      labelText: label,
    ),
    dropdownStyleData: DropdownStyleData(
      maxHeight: 240,
      decoration: BoxDecoration(
        color:
            Theme.of(context).cardTheme.color ??
            Theme.of(context).colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      offset: const Offset(0, -6),
    ),
    iconStyleData: IconStyleData(
      icon: Icon(
        LucideIcons.chevronDown,
        size: 18,
        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5),
      ),
    ),
    style: Theme.of(context).textTheme.bodyMedium,
    items:
        items
            .map(
              (item) => DropdownMenuItem<T>(
                value: isInt ? item['id'] as T : item['value'] as T,
                child: Text(
                  item['title'] ?? item['name'] ?? 'Noma’lum'.tr,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            )
            .toList(),
    onChanged: onChanged,
    hint: Text(
      'Tanlang'.tr,
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.42),
      ),
    ),
  );

  /// Surat tanlash. Surat qoʻyilmaganda — konturli boʻsh maydon.
  Widget _buildImagePicker(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final radius = BorderRadius.circular(AppTheme.radiusCard);

    return Obx(() {
      final image = controller.selectedImage.value;

      return Material(
        color: theme.cardTheme.color ?? colors.surfaceContainer,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: controller.pickImage,
          child: Container(
            height: 210,
            width: double.infinity,
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(
                color:
                    image != null
                        ? colors.primary.withValues(alpha: 0.35)
                        : colors.onSurface.withValues(alpha: 0.12),
                width: image != null ? 1.4 : 1.2,
              ),
            ),
            child:
                image == null
                    ? Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 52,
                          height: 52,
                          decoration: BoxDecoration(
                            color: colors.primary.withValues(alpha: 0.12),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            LucideIcons.imagePlus,
                            size: 23,
                            color: colors.primary,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          'Surat yuklash'.tr,
                          style: theme.textTheme.titleSmall,
                        ),
                      ],
                    )
                    : _selectedImageWidget(image, fit: BoxFit.cover),
          ),
        ),
      );
    });
  }

  Widget _selectedImageWidget(
    XFile image, {
    double? height,
    double? width,
    BoxFit fit = BoxFit.cover,
  }) => FutureBuilder(
    future: image.readAsBytes(),
    builder: (context, snapshot) {
      if (!snapshot.hasData) {
        return SizedBox(
          height: height,
          width: width,
          child: const Center(child: CircularProgressIndicator()),
        );
      }
      return Image.memory(
        snapshot.data!,
        height: height,
        width: width,
        fit: fit,
      );
    },
  );

  Widget _buildMapPicker(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      AppSectionLabel(text: '${'Joylashuvni tanlang'.tr} *'),
      SizedBox(height: AppDimensions.paddingSmall),
      SizedBox(
        width: double.infinity,
        child: FilledButton.icon(
          onPressed: _chooseCurrentLocation,
          style: FilledButton.styleFrom(
            backgroundColor: AppColors.primaryNavy,
            foregroundColor: Colors.white,
            minimumSize: const Size.fromHeight(46),
          ),
          icon: const Icon(LucideIcons.locate, size: 18),
          label: Text('Turgan joyimni belgilash'.tr),
        ),
      ),
      SizedBox(height: AppDimensions.paddingSmall),
      if (_mapTilesUnavailable)
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: const Icon(LucideIcons.mapPinOff),
          title: Text('Xarita yuklanmadi'.tr),
          subtitle: Text(
            'Xaritani qayta yuklang yoki joriy joylashuvingizni tanlang.'.tr,
          ),
          trailing: IconButton(
            tooltip: 'Qayta yuklash'.tr,
            icon: const Icon(LucideIcons.refreshCw),
            onPressed:
                () => setState(() {
                  _mapTilesUnavailable = false;
                  _mapTileAttempt++;
                }),
          ),
        ),
      Stack(
        children: [
          Container(
            height: Responsive.scaleHeight(300, context),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppTheme.radiusCard),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppTheme.radiusCard),
              child: FormField<String>(
                key: _locationFieldKey,
                validator:
                    (value) =>
                        controller.coordinates == null
                            ? 'Joylashuv tanlanishi shart'.tr
                            : null,
                builder:
                    (formFieldState) => Column(
                      children: [
                        Expanded(
                          child: FlutterMap(
                            mapController: _animatedMapController.mapController,
                            options: MapOptions(
                              initialCenter: controller.selectedLocation.value,
                              initialZoom: controller.currentZoom.value,
                              onTap: (tapPosition, point) {
                                controller.updateLocation(point, _moveMap);
                                formFieldState.didChange(point.toString());
                              },
                              onMapReady: () {
                                controller.isMapReady.value = true;
                              },
                            ),
                            children: [
                              TileLayer(
                                key: ValueKey(_mapTileAttempt),
                                urlTemplate: const String.fromEnvironment(
                                  'ISHTOPCHI_MAP_TILE_URL',
                                  defaultValue:
                                      'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                ),
                                evictErrorTileStrategy:
                                    EvictErrorTileStrategy.dispose,
                                errorTileCallback: (_, _, _) {
                                  WidgetsBinding.instance.addPostFrameCallback((
                                    _,
                                  ) {
                                    if (mounted &&
                                        _step == 1 &&
                                        !_mapTilesUnavailable) {
                                      setState(
                                        () => _mapTilesUnavailable = true,
                                      );
                                    }
                                  });
                                },
                                userAgentPackageName: 'torex.top.ishtopchi',
                                tileProvider: NetworkTileProvider(
                                  headers: {
                                    'User-Agent':
                                        'IshTopchi (+https://ishtopchi.uz)',
                                  },
                                ),
                              ),
                              Obx(
                                () => MarkerLayer(
                                  markers: [
                                    if (controller.currentLocation.value !=
                                        null)
                                      Marker(
                                        width: 40.0,
                                        height: 40.0,
                                        point:
                                            controller.currentLocation.value!,
                                        child: const AppMapPin(accent: false),
                                      ),
                                    Marker(
                                      width: 40.0,
                                      height: 40.0,
                                      point: controller.selectedLocation.value,
                                      child: const AppMapPin(),
                                    ),
                                  ],
                                ),
                              ),
                              const AppMapAttribution(),
                            ],
                          ),
                        ),
                        if (formFieldState.hasError)
                          Padding(
                            padding: const EdgeInsets.only(top: 8.0),
                            child: Text(
                              formFieldState.errorText!,
                              style: Theme.of(
                                context,
                              ).textTheme.bodySmall?.copyWith(
                                color: Theme.of(context).colorScheme.error,
                                fontSize: 12,
                              ),
                            ),
                          ),
                      ],
                    ),
              ),
            ),
          ),
          Positioned(
            right: AppDimensions.paddingSmall,
            top: AppDimensions.paddingSmall,
            child: Column(
              children: [
                _MapControl(
                  icon: LucideIcons.plus,
                  onPressed: () => controller.zoomIn(_moveMap),
                ),
                SizedBox(height: AppDimensions.paddingSmall),
                _MapControl(
                  icon: LucideIcons.minus,
                  onPressed: () => controller.zoomOut(_moveMap),
                ),
                SizedBox(height: AppDimensions.paddingSmall),
                _MapControl(
                  icon: LucideIcons.locate,
                  accent: true,
                  tooltip: 'Joriy joylashuvni aniqlash'.tr,
                  onPressed: _chooseCurrentLocation,
                ),
              ],
            ),
          ),
        ],
      ),
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: Text('Xaritaga bosib joyni belgilang'.tr),
      ),
    ],
  );

  Future<void> _chooseCurrentLocation() async {
    FocusScope.of(context).unfocus();
    await controller.getCurrentLocation(_moveMap);
    if (!mounted || controller.coordinates == null) return;
    _locationFieldKey.currentState?.didChange(
      controller.coordinates.toString(),
    );
  }

  Widget _buildTextField(
    BuildContext context,
    TextEditingController controller,
    String label,
    String hint, {
    int maxLines = 1,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
    List<TextInputFormatter>? inputFormatters,
    GlobalKey<FormFieldState>? fieldKey,
    TextInputAction? textInputAction,
    IconData? prefixIcon,
    // Bezak mavzudagi `inputDecorationTheme` dan keladi.
  }) => TextFormField(
    key: fieldKey,
    controller: controller,
    maxLines: maxLines,
    maxLength:
        keyboardType == TextInputType.phone
            ? 25
            : keyboardType == TextInputType.emailAddress
            ? 254
            : keyboardType == TextInputType.number
            ? 20
            : maxLines > 1
            ? 5000
            : 120,
    keyboardType: keyboardType,
    inputFormatters: inputFormatters,
    style: Theme.of(context).textTheme.bodyMedium,
    validator: validator,
    textInputAction: textInputAction,
    decoration: InputDecoration(
      labelText: label,
      hintText: hint,
      prefixIcon: prefixIcon == null ? null : Icon(prefixIcon, size: 19),
    ),
  );

  Widget _buildDropdownField<T>(
    BuildContext context,
    String label,
    RxList<dynamic> items,
    Rx<T?> selectedValue,
    IconData icon,
    Function(T?) onChanged, {
    String? Function(T?)? validator,
    bool isInt = false,
    GlobalKey<FormFieldState>? fieldKey,
  }) => DropdownButtonFormField2<T>(
    key: fieldKey,
    value: selectedValue.value,
    isExpanded: true,
    validator: validator,
    decoration: InputDecoration(
      prefixIcon: Icon(icon, size: 18),
      labelText: label,
    ),
    dropdownStyleData: DropdownStyleData(
      maxHeight: 240,
      decoration: BoxDecoration(
        color:
            Theme.of(context).cardTheme.color ??
            Theme.of(context).colorScheme.surfaceContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      offset: const Offset(0, -6),
    ),
    iconStyleData: IconStyleData(
      icon: Icon(
        LucideIcons.chevronDown,
        size: 18,
        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.5),
      ),
    ),
    style: Theme.of(context).textTheme.bodyMedium,
    items:
        items.map((item) {
          return DropdownMenuItem<T>(
            value:
                (item['id'] != null)
                    ? (isInt ? item['id'] as T : item['id'].toString() as T)
                    : item['value']
                        as T, // Bu qator o'zgardi: id mavjud bo'lsa, to'g'ri tipga o'tkazamiz
            child: Text(
              item['title'] ?? item['name'] ?? 'Noma’lum'.tr,
              overflow: TextOverflow.ellipsis,
            ),
          );
        }).toList(),
    onChanged: onChanged,
    hint: Text(
      'Tanlang'.tr,
      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.42),
      ),
    ),
  );

  /// Formani tekshirib, e’lonni ko‘rib chiqish bosqichiga o‘tkazadi.
  ///
  /// Ilgari qizil edi — qizil ilovada xato va oʻchirish uchun ishlatiladi.
  /// Asosiy harakat uchun brend rangi toʻgʻriroq.
  Widget _buildSubmitButton(BuildContext context) => Obx(
    () => PremiumButton(
      label: 'Ko‘rib chiqish'.tr,
      icon: LucideIcons.arrowRight,
      loading: controller.isSubmitting.value,
      onPressed:
          controller.isSubmitting.value
              ? null
              : () {
                FocusScope.of(context).unfocus();
                if (_formKey.currentState?.validate() == true) {
                  controller.isMapReady.value = false;
                  setState(() => _step = 2);
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (_scrollController.hasClients) {
                      _scrollController.jumpTo(0);
                    }
                  });
                } else {
                  setState(() {
                    _reviewError =
                        'Belgilanmagan yoki noto‘g‘ri maydonlarni tekshiring.'
                            .tr;
                  });
                  WidgetsBinding.instance.addPostFrameCallback((_) {
                    if (mounted) _scrollToErrorField();
                  });
                }
              },
    ),
  );
}

/// Xarita ustidagi dumaloq boshqaruv tugmasi.
class _MapControl extends StatefulWidget {
  const _MapControl({
    required this.icon,
    required this.onPressed,
    this.accent = false,
    this.tooltip,
  });

  final IconData icon;
  final VoidCallback onPressed;
  final bool accent;
  final String? tooltip;

  @override
  State<_MapControl> createState() => _MapControlState();
}

class _MapControlState extends State<_MapControl> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed != value) setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final foreground = widget.accent ? colors.primary : colors.onSurface;

    Widget button = AnimatedScale(
      scale: _pressed ? 0.9 : 1.0,
      duration: const Duration(milliseconds: 150),
      curve: Curves.easeOut,
      child: Material(
        color: colors.surfaceContainer,
        shape: CircleBorder(
          side: BorderSide(color: colors.onSurface.withValues(alpha: 0.08)),
        ),
        child: InkWell(
          onTap: widget.onPressed,
          onTapDown: (_) => _setPressed(true),
          onTapUp: (_) => _setPressed(false),
          onTapCancel: () => _setPressed(false),
          customBorder: const CircleBorder(),
          child: SizedBox(
            width: 40,
            height: 40,
            child: Icon(widget.icon, size: 17, color: foreground),
          ),
        ),
      ),
    );

    if (widget.tooltip != null) {
      button = Tooltip(message: widget.tooltip!, child: button);
    }
    return button;
  }
}
