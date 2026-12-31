import '../../ai/quick_assist.dart';
import '../../ai/voice_input.dart';
import '../../../core/utils/breakpoints.dart';
import 'package:flutter_svg/flutter_svg.dart';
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
import 'package:latlong2/latlong.dart' show LatLng;
import 'package:mask_text_input_formatter/mask_text_input_formatter.dart';
import '../../../common/widgets/app_ui.dart';
import '../../../common/widgets/map_attribution.dart';
import '../../../common/widgets/not_logged.dart';
import '../../../common/widgets/success_notification.dart';
import '../../../config/theme/app_colors.dart';
import '../../../config/theme/app_dimensions.dart';
import '../../../config/theme/app_theme.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/utils/salary_format.dart';
import '../controllers/ad_posting_controller.dart';

class AdPostingScreen extends StatefulWidget {
  const AdPostingScreen({super.key, this.initialPostType = 'JOB'});

  final String initialPostType;

  @override
  State<AdPostingScreen> createState() => _AdPostingScreenState();
}

class _AdPostingScreenState extends State<AdPostingScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  final AdPostingController controller = Get.find<AdPostingController>();
  final FuncController funcController = Get.find<FuncController>();
  late final AnimatedMapController _animatedMapController;
  late final Worker _submissionWorker;
  Worker? _noteWorker;
  void _takeNote(String? note) {
    if (note == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted || controller.requestedNote.value != note) return;
      controller.requestedNote.value = null;
      if (funcController.barIndex.value != 2 ||
          !funcController.hasToken.value ||
          controller.isSubmitting.value)
        return;
      if (_step == 1) {
        await _autoSaveDraft();
        if (!mounted) return;
        if (_savingDraft ||
            (_draftSnapshot != _lastDraftSnapshot &&
                (controller.contentController.text.isNotEmpty ||
                    controller.titleController.text.isNotEmpty))) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Joriy qoralamani saqlab, qayta urinib ko‘ring.'),
            ),
          );
          return;
        }
        controller.isMapReady.value = false;
        setState(() => _step = 0);
      }
      await _quickPost(note);
    });
  }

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
  var _districtFieldKey = GlobalKey<FormFieldState>();
  final _locationTitleFieldKey =
      GlobalKey<FormFieldState>(); // Yangi kalit manzil matn maydoni uchun
  final _locationFieldKey = GlobalKey<FormFieldState>(); // Xarita maydoni uchun
  final _phoneFieldKey = GlobalKey<FormFieldState>();
  final _emailFieldKey = GlobalKey<FormFieldState>();

  int _step = 0;
  bool _quickDraft = false;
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
    controller.jobDetails,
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
    if (_step != 1 || _savingDraft || controller.isSubmitting.value) return;
    if (controller.requirements.text.trim().isEmpty &&
        controller.workHours.text.trim().isEmpty &&
        controller.titleController.text.trim().isEmpty &&
        controller.contentController.text.trim().isEmpty &&
        controller.selectedImage.value == null) {
      return;
    }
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
    ...jobTypes.where((e) => !['DAILY', 'REMOTE'].contains(e['value'])),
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
      return _fixed ||
              (_isServiceAd && controller.servicePriceType.value == 'FIXED')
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
    if (from != null && amount < from) {
      return 'Yuqori narx pastki narxdan kam bo‘lmasin';
    }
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
    if (widget.initialPostType == 'JOB') {
      _noteWorker = ever<String?>(controller.requestedNote, _takeNote);
      _takeNote(controller.requestedNote.value);
    }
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
              _openedAdKind = null;
              _fixed = false;
              _lastDraftSnapshot = null;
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
    _noteWorker?.dispose();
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
      _dateKey,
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

  static const _navy = Color(0xff03234d);
  static const _ink = Color(0xff061935);
  static const _kinds = [
    (
      'JOB',
      'Ish e’loni joylash',
      'Doimiy, to‘liq ish va uzoq muddatli hamkorlik uchun',
      'job',
      Color(0xffd6e8ff),
    ),
    (
      'DAILY',
      'Kunlik ishlar',
      'Qisqa muddatli, loyihaviy yoki vaqtinchalik ishlar',
      'daily',
      Color(0xffeae6ff),
    ),
    (
      'REMOTE',
      'Masofaviy ishlar',
      'Onlayn, frilanser va masofadan bajariladigan ishlar',
      'remote',
      Color(0xffd7f8f1),
    ),
  ];
  bool _fixed = false, _thinking = false;
  final _dateKey = GlobalKey<FormFieldState>();
  Future<void> _back() async {
    if (_openingForm || _savingDraft || controller.isSubmitting.value) return;
    if (_step == 0 || widget.initialPostType == 'SERVICE') {
      if (Navigator.canPop(context)) {
        Navigator.pop(context);
      } else {
        funcController.setBarIndex(0);
      }
      return;
    }
    await _autoSaveDraft();
    if (!mounted) return;
    controller.isMapReady.value = false;
    setState(() {
      _step = 0;
      _reviewError = null;
    });
  }

  @override
  Widget build(BuildContext context) => Obx(() {
    final editing = _step == 1;
    final title =
        !editing
            ? 'E’lon joylash'
            : _isDailyAd
            ? 'Kunlik ishlar e’loni'
            : _isRemoteAd
            ? 'Masofaviy ish e’loni'
            : _isServiceAd
            ? 'Xizmat qo‘shish'
            : 'Ish e’loni joylash';
    final busy = controller.isSubmitting.value;
    return PopScope(
      canPop:
          funcController.barIndex.value != 2 ||
          !editing ||
          widget.initialPostType == 'SERVICE',
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _back();
      },
      child: Scaffold(
        backgroundColor: _navy,
        appBar: AppBar(
          centerTitle: true,
          backgroundColor: _navy,
          foregroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          leading: IconButton(
            tooltip: 'Orqaga'.tr,
            onPressed: _back,
            icon: const Icon(LucideIcons.arrowLeft, color: Colors.white),
          ),
          title: Text(
            title.tr,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
          actions: [
            if (editing)
              IconButton(
                tooltip: 'Qoralama saqlash'.tr,
                icon: const Icon(LucideIcons.save, color: Colors.white),
                onPressed: busy || _savingDraft ? null : _save,
              ),
          ],
        ),
        body: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [_navy, Theme.of(context).scaffoldBackgroundColor],
              stops: const [.35, .8],
            ),
          ),
          child: SafeArea(
            top: false,
            child: AppContentWidth(
              child:
                  !funcController.hasToken.value
                      ? Material(
                        color: Theme.of(context).scaffoldBackgroundColor,
                        child: NotLogged(),
                      )
                      : AbsorbPointer(
                        absorbing: busy || _openingForm,
                        child:
                            editing
                                ? _buildForm(context)
                                : _buildTypeSelection(context),
                      ),
            ),
          ),
        ),
      ),
    );
  });
  Future<void> _save() async {
    setState(() => _savingDraft = true);
    try {
      await controller.saveDraft(_selectedAdKind);
      if (mounted) {
        Get.snackbar(
          'Qoralama saqlandi'.tr,
          'Keyin davom ettirishingiz mumkin'.tr,
        );
      }
    } catch (_) {
      if (mounted) Get.snackbar('Xatolik'.tr, 'Qoralamani saqlab bo‘lmadi'.tr);
    } finally {
      if (mounted) setState(() => _savingDraft = false);
    }
  }

  static const _round = BorderRadius.vertical(top: Radius.circular(26));
  static const _shadow = [
    BoxShadow(color: Color(0x18003388), blurRadius: 12, offset: Offset(0, 5)),
  ];
  Widget _art(String asset, double width) => SvgPicture.asset(
    'assets/post_$asset.svg',
    width: width,
    height: width * .68,
    excludeFromSemantics: true,
  );
  Widget _buildTypeSelection(BuildContext context) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final service = widget.initialPostType == 'SERVICE';
    return CustomScrollView(
      slivers: [
        SliverToBoxAdapter(
          child: Container(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [_navy, Color(0xff063574), _navy],
              ),
            ),
            child: CustomPaint(
              painter: const _PostWaves(),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(22, 0, 22, 22),
                child: Column(
                  children: [
                    _art('intro', 168),
                    Text(
                      service
                          ? 'Xizmat qo‘shish'.tr
                          : 'E’lon turini tanlang'.tr,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 23,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 7),
                    Text(
                      'O‘zingizga mos e’lon turini tanlab, kerakli ma’lumotlarni to‘ldiring.'
                          .tr,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Color(0xffe1efff),
                        fontSize: 14,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        SliverToBoxAdapter(
          child: Container(
            padding: const EdgeInsets.fromLTRB(14, 18, 14, 24),
            decoration: BoxDecoration(
              borderRadius: _round,
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors:
                    dark
                        ? [const Color(0xff11243d), const Color(0xff07192e)]
                        : [Colors.white, const Color(0xffedf4ff)],
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (_openingForm) const LinearProgressIndicator(),
                if (!service) ...[
                  Material(
                    color:
                        dark
                            ? const Color(0xff2b2852)
                            : const Color(0xffedeaff),
                    borderRadius: BorderRadius.circular(20),
                    child: ListTile(
                      onTap: _openingForm ? null : _quickPost,
                      leading: const CircleAvatar(
                        backgroundColor: Color(0xff593cce),
                        foregroundColor: Colors.white,
                        child: Icon(Icons.auto_awesome),
                      ),
                      title: const Text(
                        'Tez e’lon',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      subtitle: const Text('Bir xabarda yozing yoki ayting'),
                      trailing: const Icon(Icons.mic_rounded),
                    ),
                  ),
                  const SizedBox(height: 14),
                ],
                if (service)
                  FilledButton(
                    onPressed: () => _openForm(),
                    child: Text('Davom etish'.tr),
                  )
                else
                  for (final k in _kinds)
                    Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: _shadow,
                      ),
                      child: Material(
                        color: dark ? const Color(0xff1a324d) : Colors.white,
                        borderRadius: BorderRadius.circular(20),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () {
                            _selectedAdKind = k.$1;
                            _openForm(restore: controller.hasDraft(k.$1));
                          },
                          child: Ink(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  k.$5.withValues(alpha: dark ? 0.14 : .5),
                                  k.$5.withValues(alpha: 0),
                                  k.$5.withValues(
                                    alpha:
                                        dark
                                            ? 0.12
                                            : _selectedAdKind == k.$1
                                            ? 0.9
                                            : .14,
                                  ),
                                ],
                              ),
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 16,
                            ),
                            child: Row(
                              children: [
                                _art(
                                  k.$4,
                                  MediaQuery.sizeOf(context).width < 350
                                      ? 66
                                      : 86,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        k.$2.tr,
                                        style: TextStyle(
                                          fontSize: 17,
                                          fontWeight: FontWeight.w800,
                                          color: dark ? Colors.white : _ink,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        controller.hasDraft(k.$1)
                                            ? 'Qoralamani davom ettirish'.tr
                                            : k.$3.tr,
                                        style: TextStyle(
                                          fontSize: 13,
                                          height: 1.35,
                                          color: dark ? Colors.white70 : _ink,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const Icon(
                                  LucideIcons.chevronRight,
                                  color: Color(0xff206aff),
                                  size: 21,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: dark ? Colors.white10 : const Color(0xffe1edff),
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      const Icon(LucideIcons.info, color: Color(0xff337bff)),
                      const SizedBox(width: 13),
                      Expanded(
                        child: Text(
                          'E’lonlar moderatorlar tomonidan tekshiriladi va qoidalarga mos bo‘lsa, qidiruvda ko‘rsatiladi.'
                              .tr,
                          style: const TextStyle(fontSize: 13, height: 1.4),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _options(String name, List<String> values) {
    final selected = controller.details[name];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(name.tr, style: const TextStyle(fontWeight: FontWeight.bold)),
        const SizedBox(height: 5),
        Wrap(
          spacing: 6,
          runSpacing: 5,
          children: [
            for (final v in values)
              ChoiceChip(
                shape: const StadiumBorder(),
                labelPadding: const EdgeInsets.symmetric(horizontal: 5),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                label: Text(
                  v.tr,
                  style: TextStyle(
                    fontSize: 13,
                    color:
                        selected == v
                            ? Colors.white
                            : Theme.of(context).colorScheme.onSurface,
                  ),
                ),
                selected: selected == v,
                side: const BorderSide(color: Color(0x284077bc)),
                selectedColor: _navy,
                elevation: 2,
                shadowColor: const Color(0x332050b0),
                checkmarkColor: Colors.white,
                onSelected: (_) => controller.details[name] = v,
              ),
          ],
        ),
        const SizedBox(height: 12),
      ],
    );
  }

  Widget _dailyDate() => FormField<String>(
    key: _dateKey,
    initialValue: controller.details['Boshlanish sanasi'],
    validator: (s) => s == null ? 'Ish sanasini tanlang'.tr : null,
    builder:
        (field) => InkWell(
          onTap: () async {
            final now = DateTime.now();
            final d = await showDatePicker(
              context: context,
              firstDate: DateUtils.dateOnly(now),
              lastDate: DateTime(now.year + 3),
              initialDate: now,
            );
            if (!mounted || d == null) return;
            final date =
                '${d.day.toString().padLeft(2, "0")}.${d.month.toString().padLeft(2, "0")}.${d.year}';
            field.didChange(date);
            controller.details['Boshlanish sanasi'] = date;
          },
          child: InputDecorator(
            decoration: InputDecoration(
              labelText: 'Ish sanasi *'.tr,
              errorText: field.errorText,
              prefixIcon: const Icon(LucideIcons.calendarDays),
            ),
            child: Text(field.value ?? 'Sanani tanlang'.tr),
          ),
        ),
  );
  Future<void> _quickPost([String? initial]) async {
    final text =
        initial ??
        await askOnce(
          context,
          title: 'Tez e’lon',
          hint:
              'Masalan, Qo‘qonda sotuvchi kerak, oylik 4–6 million, ish vaqti 09:00–18:00.',
          action: 'Qoralama tayyorlash',
        );
    if (!mounted || text == null || _openingForm) return;
    final note = JobNote(text);
    final kind = await showDialog<String>(
      context: context,
      builder:
          (ctx) => AlertDialog(
            title: const Text('E’lon turini tasdiqlang'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(note.title),
                  if (note.from != null)
                    Text(
                      '${formatSalary(note.from)}${note.to == null ? "" : " – ${formatSalary(note.to)}"} so‘m',
                    ),
                  if (note.hours != null) Text(note.hours!),
                  const SizedBox(height: 12),
                  const Text(
                    'Qoralama ochiladi. Ma’lumotlarni tekshirib, yetishmagan joylarni to‘ldiring.',
                  ),
                  for (final k in _kinds)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        k.$1 == note.kind
                            ? Icons.check_circle
                            : Icons.circle_outlined,
                        color: k.$1 == note.kind ? Colors.blue : null,
                      ),
                      title: Text(k.$2),
                      onTap: () => Navigator.pop(ctx, k.$1),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Bekor qilish'),
              ),
            ],
          ),
    );
    if (kind == null || !mounted) return;
    final c = controller;
    if (c.hasDraft(kind) ||
        _openedAdKind == kind && c.contentController.text.isNotEmpty) {
      final replace = await showDialog<bool>(
        context: context,
        builder:
            (ctx) => AlertDialog(
              title: const Text('Qoralama mavjud'),
              content: const Text(
                'Bu turdagi oldingi qoralamani yangi matn bilan almashtirasizmi?',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: const Text('Bekor qilish'),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: const Text('Almashtirish'),
                ),
              ],
            ),
      );
      if (!mounted || replace != true) return;
    }
    _selectedAdKind = kind;

    await _openForm(fresh: true);
    if (!mounted || _step != 1 || _openedAdKind != kind) return;
    c.titleController.text = note.title;
    c.contentController.text = note.body;
    c.requirements.text = note.requirements ?? '';
    c.workHours.text = note.hours ?? '';
    if (note.duration != null && kind == 'DAILY') {
      c.details['Ish muddati'] = '${note.duration} kun';
    }
    if (note.phone != null) {
      phoneFormatter.clear();
      c.phoneNumberController.value = phoneFormatter.formatEditUpdate(
        TextEditingValue.empty,
        TextEditingValue(text: note.phone!),
      );
    }
    if (note.from != null) {
      c.salaryFromController.text = formatSalary(note.from);
    }
    if (note.to != null) c.salaryToController.text = formatSalary(note.to);
    c.selectedCategory.value = note.match(c.categories, 'title');
    setState(() => _fixed = note.from != null);
    c.selectedRegionId.value = null;
    c.selectedDistrictId.value = null;
    int? region = note.match(c.regions, 'name');
    if (region == null && kind != 'REMOTE') {
      final districts = await c.apiController.assistantDistricts();
      if (!mounted ||
          _step != 1 ||
          _selectedAdKind != kind ||
          c.selectedRegionId.value != null)
        return;
      final district = note.match(districts, 'name');
      if (district == null) return;
      final parent =
          districts.firstWhereOrNull((row) => row['id'] == district)?['region'];
      if (parent is Map &&
          parent['id'] is int &&
          c.regions.any((r) => r['id'] == parent['id'])) {
        region = parent['id'] as int;
      }
    }
    if (region != null && kind != 'REMOTE') {
      c.selectedRegionId.value = region.toString();
      await c.loadDistricts(region);
      if (mounted &&
          _step == 1 &&
          _selectedAdKind == kind &&
          c.selectedRegionId.value == region.toString()) {
        c.selectedDistrictId.value =
            note.match(c.districts, 'name')?.toString();
      }
    }
  }

  Future<void> _ai() async {
    final c = controller;
    final action = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      builder:
          (ctx) => SafeArea(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(16),
                    child: Text(
                      'AI ga faqat sarlavha, tavsif va talablar yuboriladi va AI tarixida saqlanadi. Shaxsiy ma’lumotlarni olib tashlang. Yuborish uchun amalni tanlang.'
                          .tr,
                    ),
                  ),
                  for (final a in [
                    'Sarlavha taklif qilish',
                    'Tavsif yozish',
                    'Talablarni tuzish',
                    'Tavsif imlosini tuzatish',
                  ])
                    ListTile(
                      leading: const Icon(LucideIcons.sparkles),
                      title: Text(a.tr),
                      onTap: () => Navigator.pop(ctx, a),
                    ),
                ],
              ),
            ),
          ),
    );
    if (!mounted || action == null) return;
    final target =
        action.startsWith('Sarlavha')
            ? c.titleController
            : action.startsWith('Talab')
            ? c.requirements
            : c.contentController;
    final limit = target == c.titleController ? 120 : 500;
    final source =
        [
          c.titleController.text,
          c.contentController.text,
          c.requirements.text,
        ].join('\n').trim();
    if (source.isEmpty) {
      Get.snackbar(
        'AI yordamchi'.tr,
        'Avval ish nomini yoki qisqa tavsifni yozing.'.tr,
      );
      return;
    }
    final kind = _selectedAdKind;
    setState(() => _thinking = true);
    try {
      final response = await c.apiController.sendAiChat(
        '$_jobFormTitle. $action. Faqat tayyor matnni qaytar, $limit belgidan oshmasin, yangi fakt qo‘shma.\n${source.characters.take(1200)}',
      );
      final row =
          ((response['data'] ?? response)['messages'] as List).last as Map;
      final text = row['content']?.toString().trim() ?? '';
      if (row['role'] != 'assistant' ||
          text.isEmpty ||
          text.characters.length > limit) {
        throw const FormatException();
      }
      if (!mounted ||
          _step != 1 ||
          kind != _selectedAdKind ||
          funcController.barIndex.value != 2) {
        return;
      }
      final apply = await showDialog<bool>(
        context: context,
        builder:
            (ctx) => AlertDialog(
              title: Text('AI taklifi'.tr),
              content: SingleChildScrollView(child: SelectableText(text)),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(ctx),
                  child: Text('Bekor qilish'.tr),
                ),
                FilledButton(
                  onPressed: () => Navigator.pop(ctx, true),
                  child: Text('Matnni qo‘llash'.tr),
                ),
              ],
            ),
      );
      if (mounted && apply == true) target.text = text;
    } catch (_) {
      if (mounted) {
        Get.snackbar(
          'AI yordamchi'.tr,
          'Mos taklif olinmadi. Qayta urinib ko‘ring.'.tr,
        );
      }
    } finally {
      if (mounted) setState(() => _thinking = false);
    }
  }

  void _submit() {
    FocusScope.of(context).unfocus();
    if (_formKey.currentState?.validate() != true ||
        !controller.validateForm()) {
      setState(
        () =>
            _reviewError =
                controller.listingContent.length > 5000
                    ? 'Tavsif va qo‘shimcha ma’lumotlar 5000 belgidan oshmasin.'
                        .tr
                    : 'Majburiy maydonlarni tekshiring.'.tr,
      );
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _scrollToErrorField();
      });
      return;
    }
    setState(() => _reviewError = null);
    controller.submitAd();
  }

  Widget _buildForm(BuildContext context) {
    final c = controller;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final info = _kinds.firstWhere(
      (k) => k.$1 == _selectedAdKind,
      orElse: () => _kinds.first,
    );
    return ClipRRect(
      borderRadius: _round,
      child: Material(
        color: dark ? const Color(0xff11243d) : const Color(0xfffbfcff),
        child: SingleChildScrollView(
          controller: _scrollController,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 30),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    vertical: 12,
                    horizontal: 6,
                  ),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors:
                          dark
                              ? [Colors.white10, Colors.white12]
                              : [Colors.white, info.$5],
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Row(
                    children: [
                      _art(info.$4, 90),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _isServiceAd
                                  ? 'Xizmat ma’lumotlari'.tr
                                  : _jobFormTitle.tr,
                              style: const TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            Text(
                              _isServiceAd
                                  ? 'Xizmatni tavsiflang'.tr
                                  : info.$3.tr,
                              style: const TextStyle(fontSize: 13),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                if (_quickDraft)
                  Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Theme.of(context).colorScheme.secondaryContainer,
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Qoralamani tekshiring',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const Text(
                          'Maosh, vaqt va telefon raqamini tekshirib, bo‘sh maydonlarni to‘ldiring.',
                        ),
                        Obx(
                          () => Wrap(
                            spacing: 6,
                            children: [
                              if (c.selectedCategory.value == null)
                                const Chip(label: Text('Kategoriya')),
                              if (!_isRemoteAd &&
                                  c.selectedDistrictId.value == null)
                                const Chip(label: Text('Hudud')),
                              if (!_isRemoteAd)
                                const Chip(
                                  label: Text('Xaritada joyni belgilang'),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                _buildTextField(
                  context,
                  controller.titleController,
                  '${'E’lon sarlavhasi'.tr} *'.tr,
                  _isServiceAd
                      ? 'Masalan: Uy tozalash xizmati'.tr
                      : _jobTitleHint.tr,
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
                                  (value ==
                                          AdPostingController
                                              .otherSpecialtyId &&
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

                if (_isDailyAd) ...[
                  _dailyDate(),
                  const SizedBox(height: 14),
                  _options('Ish muddati', [
                    '1 kun',
                    '2 kun',
                    '3 kun',
                    '4 kun',
                    '5 kun',
                    '1 hafta',
                    '2 hafta',
                  ]),
                  _options('Ish turi', [
                    'Kunlik ish',
                    'Vaqtinchalik ish',
                    'Loyiha asosida',
                  ]),
                ],
                if (_isRemoteAd)
                  _options('Ish turi', [
                    'To‘liq masofaviy',
                    'Qisman masofaviy',
                    'Loyiha asosida',
                    'Doimiy ish',
                  ]),
                _buildTextField(
                  context,
                  controller.contentController,
                  _isServiceAd
                      ? '${'Xizmat tavsifi'.tr} *'
                      : '${'Ish tavsifi'.tr} *',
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

                if (!_isServiceAd) ...[
                  Align(
                    alignment: Alignment.centerRight,
                    child: TextButton.icon(
                      onPressed: _thinking ? null : _ai,
                      icon: const Icon(LucideIcons.sparkles, size: 18),
                      label: Text(
                        _thinking ? 'Tayyorlanmoqda…'.tr : 'AI yordamchi'.tr,
                      ),
                    ),
                  ),
                  _buildTextField(
                    context,
                    c.requirements,
                    'Talablar'.tr,
                    'Kerakli ko‘nikmalar va shartlar'.tr,
                    maxLines: 2,
                    keyboardType: TextInputType.multiline,
                  ),
                  const SizedBox(height: 14),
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
                    ),
                  if (_isDailyAd || _isRemoteAd)
                    _buildDropdownJobType<String>(
                      context,
                      'Ish jadvali'.tr,
                      employmentTypes,
                      controller.selectedEmploymentType,
                      LucideIcons.clock,
                      (value) =>
                          controller.selectedEmploymentType.value = value ?? '',
                    ),
                  if (!_isRemoteAd) ...[
                    const SizedBox(height: 16),
                    _buildTextField(
                      context,
                      c.workHours,
                      'Ish vaqti'.tr,
                      '09:00 – 18:00',
                      prefixIcon: LucideIcons.clock,
                    ),
                  ],
                  if (_isRemoteAd) ...[
                    const SizedBox(height: 12),
                    _options('Tajriba', [
                      'Muhim emas',
                      '1 yilgacha',
                      '1–3 yil',
                      '3 yildan ortiq',
                    ]),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text('Portfolio talab qilinadi'.tr),
                      value: c.details['Portfolio'] == 'Talab qilinadi',
                      onChanged:
                          (v) =>
                              c.details['Portfolio'] =
                                  v ? 'Talab qilinadi' : 'Shart emas',
                    ),
                  ],
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: Text('Aniq summa kiritish'.tr),
                    subtitle: Text(_fixed ? 'So‘m'.tr : 'Kelishiladi'.tr),
                    value: _fixed,
                    onChanged:
                        (v) => setState(() {
                          _fixed = v;
                          if (!v) {
                            c.salaryFromController.clear();
                            c.salaryToController.clear();
                          }
                        }),
                  ),
                  if (_fixed)
                    _options(
                      'To‘lov davri',
                      _isDailyAd
                          ? ['Kunlik', 'Loyiha uchun']
                          : ['Oylik', 'Kunlik', 'Soatlik', 'Loyiha uchun'],
                    ),
                ],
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
                        setState(
                          () => controller.servicePriceType.value = value,
                        );
                      }
                    },
                  ),
                  SizedBox(height: AppDimensions.paddingMedium),
                ],
                if (_isServiceAd
                    ? controller.servicePriceType.value == 'FIXED'
                    : _fixed)
                  AppSectionLabel(
                    text:
                        _isServiceAd
                            ? 'Narx oralig‘i'
                            : _isRemoteAd || _isDailyAd
                            ? 'To‘lov oralig‘i'
                            : 'Oylik oralig‘i',
                  ),
                if (_isServiceAd
                    ? controller.servicePriceType.value == 'FIXED'
                    : _fixed)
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
                if (_isServiceAd
                    ? controller.servicePriceType.value == 'FIXED'
                    : _fixed)
                  SizedBox(height: AppDimensions.paddingMedium),
                if (_selectedAdKind == 'SERVICE') ...[
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final fieldWidth =
                          constraints.maxWidth < 390
                              ? constraints.maxWidth
                              : (constraints.maxWidth -
                                      AppDimensions.paddingMedium) /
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

                if (!_isRemoteAd) ...[
                  _buildDropdownField<String>(
                    context,
                    '${'Viloyat'.tr} *',
                    controller.regions,
                    controller.selectedRegionId,
                    LucideIcons.map,
                    (value) {
                      if (value == controller.selectedRegionId.value) return;
                      _districtFieldKey = GlobalKey<FormFieldState>();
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
                        (value) =>
                            value == null
                                ? 'Viloyat tanlanishi shart'.tr
                                : null,
                    fieldKey: _regionFieldKey,
                  ),
                  Obx(() {
                    final region = controller.selectedRegionId.value;
                    if (region == null) return const SizedBox.shrink();
                    return Padding(
                      padding: EdgeInsets.only(
                        top: AppDimensions.paddingMedium,
                      ),
                      child:
                          controller.isLoadingDistricts.value
                              ? const LinearProgressIndicator()
                              : controller.districts.isEmpty
                              ? TextButton.icon(
                                onPressed:
                                    () => controller.loadDistricts(
                                      int.parse(region),
                                    ),
                                icon: const Icon(Icons.refresh),
                                label: const Text('Tumanlarni qayta yuklash'),
                              )
                              : _buildDropdownField<String>(
                                context,
                                '${'Tuman'.tr} *',
                                controller.districts,
                                controller.selectedDistrictId,
                                LucideIcons.mapPin,
                                (value) =>
                                    controller.selectedDistrictId.value = value,
                                validator:
                                    (value) =>
                                        value == null
                                            ? 'Tuman tanlanishi shart'.tr
                                            : null,
                                fieldKey: _districtFieldKey,
                              ),
                    );
                  }),
                  SizedBox(height: AppDimensions.paddingMedium),
                  _buildTextField(
                    context,
                    controller.locationTitleController,
                    'Manzil'.tr,
                    'Ko‘cha va uy raqami'.tr,
                    maxLines: 1,
                    keyboardType: TextInputType.text,
                    fieldKey: _locationTitleFieldKey,
                    textInputAction: TextInputAction.next,
                    prefixIcon: LucideIcons.mapPin,
                  ),
                  SizedBox(height: AppDimensions.paddingMedium),

                  _buildMapPicker(context),
                  SizedBox(height: AppDimensions.paddingMedium),
                ],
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

                if (!_isRemoteAd)
                  _buildTextField(
                    context,
                    controller.emailController,
                    'Email'.tr,
                    'email@example.com',
                    maxLines: 1,
                    keyboardType: TextInputType.emailAddress,
                    fieldKey: _emailFieldKey,
                    validator: _validateEmail,
                    prefixIcon: LucideIcons.mail,
                  ),

                const SizedBox(height: 16),
                _buildImagePicker(context),
                const SizedBox(height: 20),
                if (_reviewError != null || c.submissionError.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Text(
                      _reviewError ?? c.submissionError.value,
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ),
                Container(
                  width: double.infinity,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(28),
                    boxShadow: _shadow,
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xff097eef), Color(0xff043e96), _navy],
                    ),
                  ),
                  child: TextButton.icon(
                    style: TextButton.styleFrom(
                      foregroundColor: Colors.white,
                      minimumSize: const Size(0, 54),
                    ),
                    onPressed:
                        _thinking || _savingDraft || c.isSubmitting.value
                            ? null
                            : _submit,
                    icon: const Icon(LucideIcons.send),
                    label: Text(
                      c.isSubmitting.value
                          ? 'Yuborilmoqda…'.tr
                          : 'E’lonni joylash'.tr,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _openForm({bool restore = false, bool fresh = false}) async {
    if (_openingForm) return;
    setState(() => _openingForm = true);
    try {
      if (!_isRemoteAd && controller.regions.isEmpty) {
        await controller.loadRegions();
      }
      if (!mounted) return;
      if (restore) {
        final kind = await controller.restoreDraft(_selectedAdKind);
        if (kind == null) throw StateError('Draft missing');
        if (!mounted) return;
        _selectedAdKind = kind;
        phoneFormatter.clear();
        final formatted = phoneFormatter.formatEditUpdate(
          TextEditingValue.empty,
          TextEditingValue(
            text: controller.phoneNumberController.text.replaceFirst(
              RegExp(r'^\+?998\s*'),
              '',
            ),
          ),
        );
        controller.phoneNumberController.value = formatted;
        _openedAdKind = kind;
      } else {
        final sameKind = !fresh && _openedAdKind == _selectedAdKind;
        controller.selectedPostType.value = _isServiceAd ? 'SERVICE' : 'JOB';
        if (!sameKind) {
          if (fresh || _openedAdKind != null) {
            controller.resetFields();
            phoneFormatter.clear();
            controller.phoneNumberController.text = '+998 ';
            _lastDraftSnapshot = null;
          }
          controller.setDetails(_selectedAdKind);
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
        controller.submissionError.value = '';
        setState(() {
          _reviewError = null;
          if (controller.phoneNumberController.text.isEmpty) {
            phoneFormatter.clear();
            controller.phoneNumberController.text = '+998 ';
          }
          _fixed =
              !_isServiceAd &&
              (controller.salaryFromController.text.isNotEmpty ||
                  controller.salaryToController.text.isNotEmpty);
          _quickDraft = fresh;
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
  }) => _label(
    context,
    label,
    DropdownButtonFormField2<T>(
      key: fieldKey,
      value: selectedValue.value,
      isExpanded: true,
      validator: validator,
      decoration: InputDecoration(
        prefixIcon: Icon(icon, size: 18),
        isDense: true,
        filled: true,
        fillColor:
            Theme.of(context).brightness == Brightness.light
                ? Colors.white
                : const Color(0xff1c3452),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0x446c99ca)),
        ),
        contentPadding: const EdgeInsets.symmetric(
          vertical: 14,
          horizontal: 14,
        ),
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
          color: Theme.of(
            context,
          ).colorScheme.onSurface.withValues(alpha: 0.42),
        ),
      ),
    ),
  );

  /// Surat tanlash. Surat qoʻyilmaganda — konturli boʻsh maydon.

  Widget _buildImagePicker(BuildContext context) {
    final image = controller.selectedImage.value;
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: 12,
      runSpacing: 8,
      children: [
        if (image != null)
          Stack(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: _selectedImageWidget(
                  image,
                  width: 100,
                  height: 92,
                  fit: BoxFit.cover,
                ),
              ),
              Positioned(
                top: 0,
                right: 0,
                child: IconButton.filled(
                  tooltip: 'Rasmni olib tashlash'.tr,
                  onPressed: () => controller.selectedImage.value = null,
                  icon: const Icon(Icons.close, size: 18),
                ),
              ),
            ],
          ),
        OutlinedButton.icon(
          onPressed: controller.pickImage,
          icon: const Icon(LucideIcons.imagePlus),
          label: Text(
            image == null ? 'Rasm qo‘shish (ixtiyoriy)'.tr : 'Almashtirish'.tr,
          ),
          style: OutlinedButton.styleFrom(
            minimumSize: const Size(0, 72),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
            ),
          ),
        ),
      ],
    );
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

  Widget _label(BuildContext context, String label, Widget child) {
    final required = label.endsWith(' *');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!required)
          Text(
            label,
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
          )
        else
          Text.rich(
            TextSpan(
              text: label.substring(0, label.length - 2),
              children: [
                const TextSpan(
                  text: ' *',
                  style: TextStyle(color: Color(0xffed3131)),
                ),
              ],
            ),
            style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800),
          ),
        const SizedBox(height: 6),
        DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            boxShadow: const [
              BoxShadow(
                blurRadius: 7,
                offset: Offset(0, 3),
                color: Color(0x110047a3),
              ),
            ],
          ),
          child: child,
        ),
      ],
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
  }) => _label(
    context,
    label,
    TextFormField(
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
              ? (controller.text.length > 500 ? 5000 : 500)
              : 120,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      style: Theme.of(context).textTheme.bodyMedium,
      validator: validator,
      textInputAction: textInputAction,
      decoration: InputDecoration(
        counterText: maxLines == 1 ? '' : null,
        errorMaxLines: 3,
        isDense: true,
        filled: true,
        fillColor:
            Theme.of(context).brightness == Brightness.light
                ? Colors.white
                : const Color(0xff1c3452),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0x446c99ca)),
        ),
        contentPadding: const EdgeInsets.symmetric(
          vertical: 14,
          horizontal: 14,
        ),
        hintText: hint,
        prefixIcon: prefixIcon == null ? null : Icon(prefixIcon, size: 19),
      ),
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
  }) => _label(
    context,
    label,
    DropdownButtonFormField2<T>(
      key: fieldKey,
      value: selectedValue.value,
      isExpanded: true,
      validator: validator,
      decoration: InputDecoration(
        prefixIcon: Icon(icon, size: 18),
        isDense: true,
        filled: true,
        fillColor:
            Theme.of(context).brightness == Brightness.light
                ? Colors.white
                : const Color(0xff1c3452),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0x446c99ca)),
        ),
        contentPadding: const EdgeInsets.symmetric(
          vertical: 14,
          horizontal: 14,
        ),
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
          color: Theme.of(
            context,
          ).colorScheme.onSurface.withValues(alpha: 0.42),
        ),
      ),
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

class _PostWaves extends CustomPainter {
  const _PostWaves();
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height * .42;
    final path =
        Path()
          ..moveTo(0, h)
          ..cubicTo(w * .2, h - 65, w * .35, h + 55, w * .6, h)
          ..quadraticBezierTo(w * .82, h - 44, w, h - 9)
          ..lineTo(w, h + 56)
          ..lineTo(0, h + 56)
          ..close();
    canvas.drawPath(
      path,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0x665484ff), Color(0x0003234d)],
        ).createShader(Rect.fromLTWH(0, h - 35, w, 85)),
    );
  }

  @override
  bool shouldRepaint(_PostWaves oldDelegate) => false;
}
