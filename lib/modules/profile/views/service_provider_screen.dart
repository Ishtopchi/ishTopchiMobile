import '../../../core/utils/district_options.dart';
import '../../../core/utils/salary_format.dart';
import 'account_ui.dart';
import 'package:flutter/material.dart';
import 'dart:typed_data';
import 'package:dio/dio.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../controllers/api_controller.dart';
import '../../../controllers/funcController.dart';
import '../../../core/models/post_model.dart';
import '../../../config/routes/app_routes.dart';
import '../../../common/widgets/premium_components.dart';
import '../../../config/theme/app_colors.dart';

class ServiceProviderScreen extends StatefulWidget {
  const ServiceProviderScreen({super.key, this.openOrders = false});
  final bool openOrders;

  @override
  State<ServiceProviderScreen> createState() => _ServiceProviderScreenState();
}

class _ServiceProviderScreenState extends State<ServiceProviderScreen> {
  final api = Get.find<ApiController>();
  final func = Get.find<FuncController>();
  final specialty = TextEditingController();
  final bio = TextEditingController();
  final years = TextEditingController();
  final address = TextEditingController();
  final serviceName = TextEditingController();
  final contactPhone = TextEditingController();
  final servicePrice = TextEditingController();
  final workHours = TextEditingController();
  String servicePriceType = 'NEGOTIABLE';
  XFile? workSample;
  Uint8List? workSamplePreview;
  String? existingWorkSampleUrl;
  List<Map<String, dynamic>> regions = [];
  List<Map<String, dynamic>> districts = [];
  String serviceScope = 'DISTRICT';
  int? serviceRegionId;
  int? serviceDistrictId;
  Map<String, dynamic>? profile;
  List<Map<String, dynamic>> orders = [];
  List<Data> serviceListings = [];
  bool loading = true;
  bool saving = false;
  bool availabilityUpdating = false;
  bool addingService = false;
  bool showServiceForm = false;
  int orderFilter = 0;
  int? editingServiceId;
  bool hasSavedProfile = false;
  bool authenticationRequired = false;
  String? error;
  String? successMessage;

  bool get profileSaved => hasSavedProfile || profile?['id'] != null;

  String _errorMessage(Object exception, String fallback) {
    if (exception is DioException) {
      final status = exception.response?.statusCode;
      final data = exception.response?.data;
      final serverMessage = data is Map ? data['message']?.toString() : null;
      if (status == 401) {
        authenticationRequired = true;
        return 'Kirish muddati tugagan. Qayta kirib, profilni saqlang.';
      }
      if (status == 404) {
        return 'Xizmatlar API manzili topilmadi. Lokal server manzilini tekshiring.';
      }
      if (status == 400 || status == 409) {
        if (serverMessage?.contains('numeric field overflow') == true)
          return 'Narx juda katta. So‘mdagi summani tekshiring.';
        return serverMessage ?? fallback;
      }
      if (exception.type == DioExceptionType.connectionError ||
          exception.type == DioExceptionType.connectionTimeout) {
        return 'Lokal API serveriga ulanib bo‘lmadi. Server ishlab turganini tekshiring.';
      }
      return serverMessage ?? fallback;
    }
    if (exception is StateError) {
      final message = exception.message.toString();
      if (message.toLowerCase().contains('qayta kiring')) {
        authenticationRequired = true;
      }
      return message;
    }
    return fallback;
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    specialty.dispose();
    bio.dispose();
    years.dispose();
    address.dispose();
    serviceName.dispose();
    contactPhone.dispose();
    servicePrice.dispose();
    workHours.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
      authenticationRequired = false;
    });
    try {
      if (widget.openOrders) {
        orders = await api.fetchMyServiceOrders();
        if (mounted) setState(() => loading = false);
        return;
      }
      regions = await api.fetchRegions();
      final data = await api.fetchServiceProviderProfile();
      if (!mounted) return;
      if (data != null) {
        profile = data;
        hasSavedProfile = data['id'] != null;
        if (!showServiceForm) {
          specialty.text = '${data['specialty'] ?? ''}';
          bio.text = '${data['bio'] ?? ''}';
          years.text = '${data['experience_years'] ?? 0}';
          address.text = '${data['service_address'] ?? ''}';
        }
      }
      final listings = await api.fetchMyServiceListings();
      if (!mounted) return;
      serviceListings = listings.map(Data.fromJson).toList();
      orders = await api.fetchMyServiceOrders();
    } catch (e) {
      error = _errorMessage(e, 'Xizmat profili ma’lumotlarini olib bo‘lmadi.');
    }
    if (mounted) {
      setState(() {
        loading = false;
      });
    }
  }

  int regionRequest = 0;
  bool districtsLoading = false;
  Future<void> _selectServiceRegion(int? id, {int? districtId}) async {
    final ticket = ++regionRequest;
    final rows =
        id == null ? <Map<String, dynamic>>[] : districtOptions(id, regions);
    setState(() {
      serviceRegionId = id;
      districts = rows;
      serviceDistrictId =
          rows.any((d) => d['id'] == districtId) ? districtId : null;
      districtsLoading = id != null && rows.isEmpty;
    });
    if (id == null || !districtsLoading) return;
    final loaded = districtOptions(id, regions, await api.fetchDistricts(id));
    if (!mounted || ticket != regionRequest) return;
    setState(() {
      districtsLoading = false;
      districts = loaded;
      serviceDistrictId =
          loaded.any((d) => d['id'] == districtId) ? districtId : null;
    });
  }

  Future<void> _pickWorkSample() async {
    final image = await ImagePicker().pickImage(
      source: ImageSource.gallery,
      imageQuality: 75,
      maxWidth: 1600,
    );
    if (image == null) return;
    final bytes = await image.readAsBytes();
    if (bytes.length > 5 * 1024 * 1024) {
      if (mounted) {
        setState(() => error = 'Ish namunasi 5 MB dan kichik bo‘lsin.');
      }
      return;
    }
    if (mounted) {
      setState(() {
        workSample = image;
        workSamplePreview = bytes;
        existingWorkSampleUrl = null;
      });
    }
  }

  Future<void> _reauthenticate() async {
    await func.deleteToken();
    if (mounted) Get.offAllNamed('/login');
  }

  Future<bool> _save() async {
    if (saving) return false;
    final token = func.getToken()?.trim() ?? '';
    if (token.isEmpty) {
      setState(() {
        authenticationRequired = true;
        error = 'Kirish muddati tugagan. Profilni saqlash uchun qayta kiring.';
      });
      return false;
    }
    if (specialty.text.trim().isEmpty) {
      setState(() => error = 'Mutaxassislikni kiriting.');
      return false;
    }
    final experience = int.tryParse(years.text.trim());
    if (years.text.trim().isNotEmpty &&
        (experience == null || experience < 0 || experience > 80)) {
      setState(() => error = 'Tajriba yilini 0 dan 80 gacha kiriting.');
      return false;
    }
    setState(() {
      saving = true;
      error = null;
      successMessage = null;
      authenticationRequired = false;
    });
    try {
      profile = await api.saveServiceProviderProfile({
        'specialty': specialty.text.trim(),
        'bio': bio.text.trim(),
        'experience_years': experience ?? 0,
        'service_address': address.text.trim(),
        if (func.userMe.value.data?.district?.id != null)
          'district_id': func.userMe.value.data!.district!.id,
      });
      // Ba'zi API javoblari saqlangan profilni qaytaradi-yu, id maydonini
      // bermaydi. PATCH muvaffaqiyatli tugagan bo'lsa profil saqlangan.
      hasSavedProfile = true;
      return true;
    } catch (e) {
      if (mounted) {
        final message = _errorMessage(e, 'Xizmat profilini saqlab bo‘lmadi.');
        setState(() => error = message);
      }
      return false;
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  Future<void> _addServiceListing() async {
    if (addingService ||
        (editingServiceId == null && serviceListings.length >= 2)) {
      return;
    }
    final name = serviceName.text.trim();
    if (name.isEmpty) {
      setState(() => error = 'Xizmat nomini kiriting.');
      return;
    }
    if (contactPhone.text.replaceAll(RegExp(r'\D'), '').length < 9) {
      setState(() => error = 'Aloqa telefon raqamini kiriting.');
      return;
    }
    final token = func.getToken();
    if (token == null || token.isEmpty) {
      setState(() {
        authenticationRequired = true;
        error = 'Xizmat qo‘shish uchun qayta kiring.';
      });
      return;
    }
    final description = bio.text.trim();
    final fixedPrice = parseServicePrice(servicePrice.text);
    if (servicePriceType == 'FIXED' && fixedPrice == null) {
      setState(
        () => error = 'Narxni 1 dan 9 999 999 999 999 so‘mgacha kiriting.',
      );
      return;
    }
    final experience =
        years.text.trim().isEmpty ? 0 : int.tryParse(years.text.trim());
    if (description.isEmpty) {
      setState(() => error = 'Xizmat tavsifini kiriting.');
      return;
    }
    if (experience == null || experience < 0 || experience > 80) {
      setState(() => error = 'Tajribani 0 dan 80 yilgacha kiriting.');
      return;
    }
    if (editingServiceId == null || specialty.text.trim().isEmpty)
      specialty.text = name;
    if (serviceScope == 'REGION' && serviceRegionId == null ||
        serviceScope == 'DISTRICT' && serviceDistrictId == null) {
      setState(() => error = 'Xizmat ko‘rsatadigan hududni tanlang.');
      return;
    }
    setState(() {
      addingService = true;
      error = null;
      successMessage = null;
    });
    try {
      if (!profileSaved && !await _save()) return;
      final content =
          address.text.trim().isEmpty
              ? description
              : '$description\n\nManzil: ${address.text.trim()}';
      String? workSampleUrl = existingWorkSampleUrl;
      if (workSample != null) {
        workSampleUrl = await api.uploadImage(workSample!, token);
        if (workSampleUrl == null) {
          throw StateError(
            'Ish namunasini yuklab bo‘lmadi. Qayta urinib ko‘ring.',
          );
        }
      }
      if (editingServiceId != null) {
        await api.updateServiceListing(editingServiceId!, {
          'title': name,
          'content': content,
          'phone_number': contactPhone.text.trim(),
          'service_price_type': servicePriceType,
          'salary_from': servicePriceType == 'FIXED' ? fixedPrice : null,
          'salary_to': servicePriceType == 'FIXED' ? fixedPrice : null,
          'service_work_hours': workHours.text.trim(),
          if (workSampleUrl != null) 'picture_url': workSampleUrl,
          'service_custom_category': specialty.text.trim(),
          'service_experience_years': experience,
          'service_scope': serviceScope,
          if (serviceScope != 'COUNTRY' && serviceRegionId != null)
            'service_region_id': serviceRegionId,
          if (serviceScope == 'DISTRICT') 'district_id': serviceDistrictId,
        });
      } else {
        final created = await api.createPost(
          {
            'post_type': 'SERVICE',
            'title': name,
            'content': content,
            'phone_number': contactPhone.text.trim(),
            'salary_from': servicePriceType == 'FIXED' ? fixedPrice : null,
            'salary_to': servicePriceType == 'FIXED' ? fixedPrice : null,
            'service_work_hours': workHours.text.trim(),
            if (workSampleUrl != null) 'picture_url': workSampleUrl,
            'service_custom_category': specialty.text.trim(),
            'service_experience_years': experience,
            'service_price_type': servicePriceType,
            'is_open': true,
            'service_scope': serviceScope,
            if (serviceScope != 'COUNTRY' && serviceRegionId != null)
              'service_region_id': serviceRegionId,
            if (serviceScope == 'DISTRICT') 'district_id': serviceDistrictId,
          },
          token,
          useServiceApi: true,
        );
        if (!mounted) return;
        if (!created) {
          setState(
            () =>
                error =
                    api.lastPostError?.contains('numeric field overflow') ==
                            true
                        ? 'Narx juda katta. So‘mdagi summani tekshiring.'
                        : api.lastPostError ??
                            'Xizmat saqlanmadi. Qayta urinib ko‘ring.',
          );
          return;
        }
      }
      serviceName.clear();
      contactPhone.clear();
      servicePrice.clear();
      workHours.clear();
      servicePriceType = 'NEGOTIABLE';
      workSample = null;
      workSamplePreview = null;
      existingWorkSampleUrl = null;
      final wasEditing = editingServiceId != null;
      setState(() {
        showServiceForm = false;
        editingServiceId = null;
        successMessage =
            wasEditing
                ? 'Xizmatdagi o‘zgarishlar saqlandi.'
                : 'Xizmatingiz tasdiqlashga yuborildi.';
      });
      await _load();
      if (mounted) Get.snackbar('Xizmat', successMessage!);
    } catch (e) {
      if (mounted) {
        final message = _errorMessage(e, 'Xizmatni saqlab bo‘lmadi.');
        setState(() => error = message);
        Get.snackbar('Xizmat saqlanmadi', message);
      }
    } finally {
      if (mounted) setState(() => addingService = false);
    }
  }

  void _editService(Data listing) {
    final parts = (listing.content ?? '').split('\n\nManzil: ');
    setState(() {
      editingServiceId = listing.id;
      serviceName.text = listing.title ?? '';
      contactPhone.text = listing.phoneNumber ?? '';
      servicePriceType = listing.servicePriceType ?? 'NEGOTIABLE';
      servicePrice.text =
          listing.salaryFrom == null ? '' : formatSalary(listing.salaryFrom);
      workHours.text = listing.serviceWorkHours ?? '';
      workSample = null;
      workSamplePreview = null;
      existingWorkSampleUrl = listing.pictureUrl;
      specialty.text =
          listing.serviceCustomCategory ??
          profile?['specialty']?.toString() ??
          '';
      bio.text = parts.first;
      address.text = parts.length > 1 ? parts.last : '';
      years.text =
          '${listing.serviceExperienceYears ?? profile?['experience_years'] ?? 0}';
      serviceScope = listing.serviceScope ?? 'DISTRICT';
      serviceRegionId = listing.serviceRegionId ?? listing.district?.region?.id;
      serviceDistrictId = listing.district?.id;
      showServiceForm = true;
      error = null;
    });
    if (serviceRegionId != null) {
      _selectServiceRegion(serviceRegionId, districtId: serviceDistrictId);
    }
  }

  Future<void> _setListingAvailability(Data listing, String value) async {
    if (availabilityUpdating || listing.id == null) return;
    setState(() {
      availabilityUpdating = true;
      error = null;
    });
    try {
      final updated = await api.setServiceListingAvailability(
        listing.id!,
        value,
      );
      func.serviceListingsRevision.value++;
      if (!mounted) return;
      setState(() {
        listing.serviceAvailability =
            updated['service_availability']?.toString() ?? value;
        successMessage = 'Xizmat holati saqlandi.';
      });
    } catch (e) {
      if (mounted) {
        setState(
          () => error = _errorMessage(e, 'Xizmat holatini saqlab bo‘lmadi.'),
        );
      }
    } finally {
      if (mounted) setState(() => availabilityUpdating = false);
    }
  }

  Future<void> _deleteService(Data listing) async {
    if (listing.id == null) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder:
          (dialogContext) => AlertDialog(
            title: const Text('Xizmatni o‘chirish'),
            content: const Text(
              'Xizmat qidiruvdan olib tashlanadi. Oldingi buyurtmalar va yozishmalar saqlanadi.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Bekor qilish'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('O‘chirish'),
              ),
            ],
          ),
    );
    if (confirmed != true) return;
    try {
      await api.deleteServiceListing(listing.id!);
      if (!mounted) return;
      await _load();
      if (mounted) setState(() => successMessage = 'Xizmat o‘chirildi.');
    } catch (exception) {
      if (mounted) {
        setState(
          () => error = _errorMessage(exception, 'Xizmatni o‘chirib bo‘lmadi.'),
        );
      }
    }
  }

  Future<void> _changeOrder(int id, String status) async {
    try {
      await api.updateServiceOrder(id, status);
      await _load();
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    }
  }

  Future<void> _reviewOrder(int id, {bool reviewCustomer = false}) async {
    var rating = 5;
    final comment = TextEditingController();
    final accepted = await showDialog<bool>(
      context: context,
      builder:
          (context) => StatefulBuilder(
            builder:
                (context, setDialogState) => AlertDialog(
                  title: Text(
                    reviewCustomer ? 'Mijozni baholash' : 'Xizmatni baholash',
                  ),
                  content: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      DropdownButtonFormField<int>(
                        value: rating,
                        decoration: const InputDecoration(labelText: 'Baho'),
                        items:
                            List.generate(5, (index) => index + 1).reversed
                                .map(
                                  (value) => DropdownMenuItem(
                                    value: value,
                                    child: Text('$value yulduz'),
                                  ),
                                )
                                .toList(),
                        onChanged:
                            (value) =>
                                setDialogState(() => rating = value ?? 5),
                      ),
                      TextField(
                        controller: comment,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'Izoh (ixtiyoriy)',
                        ),
                      ),
                    ],
                  ),
                  actions: [
                    TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Bekor qilish'),
                    ),
                    FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Yuborish'),
                    ),
                  ],
                ),
          ),
    );
    if (accepted == true) {
      try {
        if (reviewCustomer) {
          await api.submitCustomerReview(id, rating, comment.text);
        } else {
          await api.submitServiceReview(id, rating, comment.text);
        }
        await _load();
      } catch (e) {
        if (mounted) setState(() => error = e.toString());
      }
    }
    comment.dispose();
  }

  Future<void> _disputeOrder(int id) async {
    final reason = TextEditingController();
    final submit = await showDialog<bool>(
      context: context,
      builder:
          (context) => AlertDialog(
            title: const Text('Buyurtma bo‘yicha shikoyat'),
            content: TextField(
              controller: reason,
              autofocus: true,
              minLines: 2,
              maxLines: 4,
              decoration: const InputDecoration(labelText: 'Sababini yozing'),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Bekor qilish'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Yuborish'),
              ),
            ],
          ),
    );
    if (submit == true && reason.text.trim().isNotEmpty) {
      try {
        await api.updateServiceOrder(id, 'DISPUTED', note: reason.text.trim());
        await _load();
      } catch (e) {
        if (mounted) setState(() => error = e.toString());
      }
    }
    reason.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final enabled = ApiController.serviceApiEnabled;
    final visibleOrders =
        orders.where((o) {
          final closed = const {'COMPLETED', 'CANCELLED'}.contains(o['status']);
          return orderFilter == 0 || (orderFilter == 1 ? !closed : closed);
        }).toList();
    return Scaffold(
      appBar: accountBar(
        context,
        widget.openOrders ? 'Buyurtmalarim' : 'Xizmatlarim',
      ),
      body:
          loading
              ? const PremiumLoadingState(label: 'Xizmatlar yuklanmoqda')
              : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
                  children: [
                    if (!enabled)
                      _notice(
                        colors,
                        'Xizmatlar moduli lokal backendga ulanmoqda. Ma’lumotlar hozircha serverga yuborilmaydi.',
                      ),
                    if (!showServiceForm && error != null)
                      _notice(colors, error!, isError: true),
                    if (successMessage != null)
                      _notice(colors, successMessage!),
                    if (authenticationRequired)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: FilledButton.icon(
                          onPressed: _reauthenticate,
                          icon: const Icon(LucideIcons.logIn),
                          label: const Text('Qayta kirish'),
                        ),
                      ),
                    if (widget.openOrders)
                      const AccountHero(
                        Icons.receipt_long_outlined,
                        'Buyurtmalarim',
                        'Jarayonni kuzating va buyurtmalarni boshqaring.',
                      ),
                    if (!widget.openOrders) ...[
                      if (!showServiceForm) ...[
                        const AccountHero(
                          Icons.handyman_outlined,
                          'Xizmatlarim',
                          'Xizmatlaringizni joylashtiring va mijoz toping.',
                        ),
                        PremiumProfileCard(
                          name:
                              '${func.userMe.value.data?.firstName ?? ''} ${func.userMe.value.data?.lastName ?? ''}'
                                      .trim()
                                      .isEmpty
                                  ? 'Xizmat ko‘rsatuvchi'
                                  : '${func.userMe.value.data?.firstName ?? ''} ${func.userMe.value.data?.lastName ?? ''}'
                                      .trim(),
                          subtitle:
                              profileSaved
                                  ? '${profile?['specialty'] ?? specialty.text}'
                                  : 'Xizmat profilini to‘ldiring',
                          avatar: CircleAvatar(
                            backgroundColor: AppColors.primaryNavy.withValues(
                              alpha: .12,
                            ),
                            child: const Icon(
                              LucideIcons.userRound,
                              color: AppColors.primaryNavy,
                            ),
                          ),
                          trailing:
                              func.userMe.value.data?.verified == true
                                  ? const Icon(
                                    LucideIcons.badgeCheck,
                                    color: AppColors.accentBlue,
                                  )
                                  : null,
                        ),
                        const SizedBox(height: 12),
                        PremiumCard(
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.home_repair_service_outlined,
                                    color: accountBlue,
                                  ),
                                  const SizedBox(width: 10),
                                  const Expanded(
                                    child: Text(
                                      'Xizmat limiti',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  PremiumStatusBadge(
                                    label:
                                        serviceListings.length.toString() +
                                        ' / 2',
                                    color: accountBlue,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  for (int i = 0; i < 2; i++)
                                    Expanded(
                                      child: Container(
                                        height: 6,
                                        margin: const EdgeInsets.symmetric(
                                          horizontal: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(
                                            8,
                                          ),
                                          color:
                                              i < serviceListings.length
                                                  ? accountBlue
                                                  : colors.onSurface.withValues(
                                                    alpha: .10,
                                                  ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        for (final listing in serviceListings)
                          _serviceSwitch(listing, enabled),
                        if (serviceListings.isEmpty && !showServiceForm)
                          const PremiumEmptyState(
                            title: 'Hali xizmat qo‘shilmagan',
                            description:
                                'Xizmat profilini to‘ldirib, birinchi xizmatingizni qo‘shing.',
                            icon: LucideIcons.wrench,
                          ),
                        if (!showServiceForm && serviceListings.length < 2)
                          SizedBox(
                            width: double.infinity,
                            child: FilledButton.icon(
                              style: FilledButton.styleFrom(
                                backgroundColor: accountBlue,
                                foregroundColor: Colors.white,
                                minimumSize: const Size(0, 50),
                              ),
                              onPressed:
                                  enabled
                                      ? () {
                                        final initialRegionId =
                                            func
                                                .userMe
                                                .value
                                                .data
                                                ?.district
                                                ?.region
                                                ?.id;
                                        final initialDistrictId =
                                            func
                                                .userMe
                                                .value
                                                .data
                                                ?.district
                                                ?.id;
                                        setState(() {
                                          editingServiceId = null;
                                          serviceName.clear();
                                          servicePrice.clear();
                                          servicePriceType = 'NEGOTIABLE';
                                          contactPhone.text =
                                              func
                                                  .userMe
                                                  .value
                                                  .data
                                                  ?.authProviders
                                                  ?.firstWhereOrNull(
                                                    (e) =>
                                                        e.providerType ==
                                                        'PHONE_NUMBER',
                                                  )
                                                  ?.providersUserId ??
                                              '';
                                          workHours.clear();
                                          workSample = null;
                                          workSamplePreview = null;
                                          existingWorkSampleUrl = null;
                                          specialty.text =
                                              profile?['specialty']
                                                  ?.toString() ??
                                              '';
                                          bio.clear();
                                          address.clear();
                                          years.clear();
                                          districts = [];
                                          error = null;
                                          successMessage = null;

                                          serviceScope = 'DISTRICT';
                                          serviceRegionId = initialRegionId;
                                          serviceDistrictId = initialDistrictId;
                                          showServiceForm = true;
                                        });
                                        if (initialRegionId != null) {
                                          _selectServiceRegion(
                                            initialRegionId,
                                            districtId: initialDistrictId,
                                          );
                                        }
                                      }
                                      : null,
                              icon: const Icon(LucideIcons.plus),
                              label: const Text('Xizmat qo‘shish'),
                            ),
                          ),
                      ],
                      if (showServiceForm)
                        PremiumCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _sectionTitle(
                                editingServiceId == null
                                    ? 'Yangi xizmat'
                                    : 'Xizmatni tahrirlash',
                              ),
                              TextField(
                                controller: serviceName,
                                maxLength: 80,
                                enabled: enabled && !addingService,
                                decoration: const InputDecoration(
                                  labelText: 'Xizmat nomi',
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: contactPhone,
                                enabled: enabled && !addingService,
                                keyboardType: TextInputType.phone,
                                maxLength: 20,
                                decoration: const InputDecoration(
                                  labelText: 'Aloqa telefon raqami',
                                  prefixIcon: Icon(LucideIcons.phone),
                                ),
                              ),
                              const SizedBox(height: 10),
                              DropdownButtonFormField<String>(
                                isExpanded: true,
                                value: servicePriceType,
                                decoration: const InputDecoration(
                                  labelText: 'Narx turi',
                                ),
                                items: const [
                                  DropdownMenuItem(
                                    value: 'NEGOTIABLE',
                                    child: Text('Narx kelishiladi'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'FIXED',
                                    child: Text('Belgilangan narx'),
                                  ),
                                ],
                                onChanged:
                                    enabled
                                        ? (value) => setState(
                                          () =>
                                              servicePriceType =
                                                  value ?? 'NEGOTIABLE',
                                        )
                                        : null,
                              ),
                              if (servicePriceType == 'FIXED') ...[
                                const SizedBox(height: 10),
                                TextField(
                                  controller: servicePrice,
                                  inputFormatters: const [
                                    SalaryInputFormatter(),
                                  ],
                                  enabled: enabled && !addingService,
                                  keyboardType: TextInputType.number,
                                  decoration: const InputDecoration(
                                    labelText: 'Xizmat narxi (UZS)',
                                    prefixIcon: Icon(LucideIcons.wallet),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 10),
                              TextField(
                                controller: workHours,
                                enabled: enabled && !addingService,
                                maxLength: 120,
                                decoration: const InputDecoration(
                                  labelText: 'Ish vaqti (ixtiyoriy)',
                                  hintText: 'Masalan, 09:00–18:00',
                                  prefixIcon: Icon(LucideIcons.clock),
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: bio,
                                enabled: enabled,
                                minLines: 2,
                                maxLines: 4,
                                maxLength: 3000,
                                decoration: const InputDecoration(
                                  labelText: 'Xizmat tavsifi *',
                                ),
                              ),
                              const SizedBox(height: 10),
                              TextField(
                                controller: years,
                                enabled: enabled,
                                keyboardType: TextInputType.number,
                                maxLength: 2,
                                decoration: const InputDecoration(
                                  labelText: 'Tajriba, yil (ixtiyoriy)',
                                ),
                              ),
                              const SizedBox(height: 10),
                              DropdownButtonFormField<String>(
                                isExpanded: true,
                                value: serviceScope,
                                decoration: const InputDecoration(
                                  labelText: 'Xizmat hududi',
                                ),
                                items: const [
                                  DropdownMenuItem(
                                    value: 'COUNTRY',
                                    child: Text('Butun O‘zbekiston'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'REGION',
                                    child: Text('Butun viloyat bo‘ylab'),
                                  ),
                                  DropdownMenuItem(
                                    value: 'DISTRICT',
                                    child: Text('Shahar yoki tuman'),
                                  ),
                                ],
                                onChanged:
                                    (value) => setState(
                                      () => serviceScope = value ?? 'DISTRICT',
                                    ),
                              ),
                              if (serviceScope != 'COUNTRY') ...[
                                const SizedBox(height: 10),
                                DropdownButtonFormField<int>(
                                  value: serviceRegionId,
                                  isExpanded: true,
                                  decoration: const InputDecoration(
                                    labelText: 'Viloyat',
                                  ),
                                  items:
                                      regions
                                          .map(
                                            (r) => DropdownMenuItem<int>(
                                              value: r['id'] as int,
                                              child: Text(
                                                '${r['name']}',
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          )
                                          .toList(),
                                  onChanged: _selectServiceRegion,
                                ),
                              ],
                              if (serviceScope == 'DISTRICT' &&
                                  serviceRegionId != null) ...[
                                const SizedBox(height: 10),
                                if (districtsLoading)
                                  const LinearProgressIndicator()
                                else if (districts.isEmpty)
                                  TextButton(
                                    onPressed:
                                        () => _selectServiceRegion(
                                          serviceRegionId,
                                        ),
                                    child: const Text(
                                      'Tumanlarni qayta yuklash',
                                    ),
                                  )
                                else
                                  DropdownButtonFormField<int>(
                                    key: ValueKey(serviceRegionId),
                                    value: serviceDistrictId,
                                    isExpanded: true,
                                    decoration: const InputDecoration(
                                      labelText: 'Shahar yoki tuman',
                                    ),
                                    items:
                                        districts
                                            .map(
                                              (d) => DropdownMenuItem<int>(
                                                value: d['id'] as int,
                                                child: Text(
                                                  '${d['name']}',
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ),
                                            )
                                            .toList(),
                                    onChanged:
                                        (id) => setState(
                                          () => serviceDistrictId = id,
                                        ),
                                  ),
                              ],
                              const SizedBox(height: 10),
                              TextField(
                                controller: address,
                                enabled: enabled,
                                maxLength: 200,
                                decoration: const InputDecoration(
                                  labelText: 'Manzil (ixtiyoriy)',
                                ),
                              ),
                              const SizedBox(height: 10),
                              OutlinedButton.icon(
                                onPressed:
                                    enabled && !addingService
                                        ? _pickWorkSample
                                        : null,
                                icon: const Icon(
                                  Icons.add_photo_alternate_outlined,
                                ),
                                label: const Text('Ish namunasini qo‘shish'),
                              ),
                              if (workSamplePreview != null)
                                const SizedBox(height: 10),
                              if (workSamplePreview != null)
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: Image.memory(
                                    workSamplePreview!,
                                    height: 150,
                                    width: double.infinity,
                                    fit: BoxFit.cover,
                                  ),
                                )
                              else if (existingWorkSampleUrl != null)
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(12),
                                  child: Image.network(
                                    existingWorkSampleUrl!.startsWith('http')
                                        ? existingWorkSampleUrl!
                                        : 'https://ishtopchi.uz$existingWorkSampleUrl',
                                    height: 150,
                                    width: double.infinity,
                                    fit: BoxFit.cover,
                                    errorBuilder:
                                        (_, __, ___) => const SizedBox.shrink(),
                                  ),
                                ),
                              const SizedBox(height: 12),
                              if (error != null) ...[
                                _notice(colors, error!, isError: true),
                                const SizedBox(height: 8),
                              ],
                              FilledButton.icon(
                                onPressed:
                                    enabled && !saving && !addingService
                                        ? _addServiceListing
                                        : null,
                                icon: const Icon(LucideIcons.save),
                                label: Text(
                                  addingService || saving
                                      ? 'Saqlanmoqda…'
                                      : 'Xizmatni saqlash',
                                ),
                              ),
                              TextButton(
                                onPressed:
                                    addingService
                                        ? null
                                        : () => setState(() {
                                          showServiceForm = false;
                                          error = null;
                                          regionRequest++;
                                        }),
                                child: const Text('Bekor qilish'),
                              ),
                            ],
                          ),
                        ),
                    ],
                    if (!showServiceForm) ...[
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(child: _sectionTitle('Buyurtmalarim')),
                          IconButton(
                            onPressed: enabled ? _load : null,
                            icon: const Icon(LucideIcons.refreshCw),
                          ),
                        ],
                      ),
                      if (orders.isNotEmpty)
                        Wrap(
                          spacing: 6,
                          children: [
                            for (int i = 0; i < 3; i++)
                              ChoiceChip(
                                showCheckmark: false,
                                label: Text(
                                  const [
                                    'Barchasi',
                                    'Jarayonda',
                                    'Yopilgan',
                                  ][i],
                                ),
                                selected: orderFilter == i,
                                onSelected:
                                    (_) => setState(() => orderFilter = i),
                              ),
                          ],
                        ),
                      if (visibleOrders.isEmpty && orders.isNotEmpty)
                        const PremiumEmptyState(
                          title: 'Bu holatda buyurtma yo‘q',
                          icon: LucideIcons.clipboardList,
                        ),
                      if (orders.isEmpty && error == null)
                        const PremiumEmptyState(
                          title: 'Hozircha buyurtmalar yo‘q',
                          icon: LucideIcons.clipboardList,
                        ),
                      ...visibleOrders.map(
                        (order) => _orderCard(order, enabled),
                      ),
                    ],
                  ],
                ),
              ),
    );
  }

  Widget _sectionTitle(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Text(
      text,
      style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
    ),
  );

  Widget _serviceSwitch(Data listing, bool enabled) {
    final approved = listing.status == 'APPROVED';
    final active = listing.serviceAvailability == 'AVAILABLE';
    final busy = listing.serviceAvailability == 'BUSY';
    final profileState = profile?['availability']?.toString();
    final profileBlocksSearch =
        profileState == 'BUSY' || profileState == 'INACTIVE';
    final price =
        listing.servicePriceType == 'NEGOTIABLE' || listing.salaryFrom == null
            ? 'Narx kelishiladi'
            : 'Narxi: ${listing.salaryFrom} UZS';
    final picture = listing.pictureUrl;
    return PremiumCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: SizedBox.square(
                  dimension: 64,
                  child:
                      picture == null || picture.isEmpty
                          ? const ColoredBox(
                            color: AppColors.background,
                            child: Icon(
                              LucideIcons.wrench,
                              color: AppColors.primaryNavy,
                            ),
                          )
                          : Image.network(
                            picture.startsWith('http')
                                ? picture
                                : 'https://ishtopchi.uz$picture',
                            fit: BoxFit.cover,
                            errorBuilder:
                                (_, _, _) => const Icon(LucideIcons.imageOff),
                          ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      listing.title ?? 'Xizmat',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      price,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          PremiumStatusBadge(
            label:
                !approved
                    ? _serviceListingStatus(listing.status)
                    : profileBlocksSearch && active
                    ? 'Profil band — qidiruvda yashirilgan'
                    : active
                    ? 'Bo‘shman · qidiruvda'
                    : busy
                    ? 'Bandman · qidiruvda yashirilgan'
                    : 'Qidiruvda yashirilgan',
            color:
                !approved
                    ? AppColors.warning
                    : active && !profileBlocksSearch
                    ? AppColors.success
                    : AppColors.secondaryText,
          ),
          if (approved) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _availabilityButton(
                    listing,
                    'AVAILABLE',
                    'Bo‘shman',
                    enabled,
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _availabilityButton(
                    listing,
                    'BUSY',
                    'Bandman',
                    enabled,
                  ),
                ),
              ],
            ),
          ],
          const Divider(height: 20),
          Wrap(
            spacing: 6,
            runSpacing: 4,
            children: [
              TextButton.icon(
                onPressed: enabled ? () => _editService(listing) : null,
                icon: const Icon(LucideIcons.pencil, size: 17),
                label: const Text('Tahrirlash'),
              ),
              TextButton.icon(
                onPressed: enabled ? () => _deleteService(listing) : null,
                icon: const Icon(LucideIcons.trash2, size: 17),
                label: const Text('O‘chirish'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _availabilityButton(
    Data listing,
    String value,
    String label,
    bool enabled,
  ) {
    final selected = listing.serviceAvailability == value;
    final colors = Theme.of(context).colorScheme;
    return OutlinedButton(
      onPressed:
          enabled && !availabilityUpdating
              ? () => _setListingAvailability(listing, value)
              : null,
      style: OutlinedButton.styleFrom(
        backgroundColor: selected ? colors.primary : colors.surface,
        foregroundColor: selected ? colors.onPrimary : colors.onSurface,
      ),
      child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
    );
  }

  Widget _notice(ColorScheme colors, String text, {bool isError = false}) =>
      Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: isError ? colors.errorContainer : colors.primaryContainer,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Text(
          text,
          style: TextStyle(
            color:
                isError ? colors.onErrorContainer : colors.onPrimaryContainer,
          ),
        ),
      );

  String _serviceListingStatus(String? value) => switch (value) {
    'APPROVED' => 'Tasdiqlangan',
    'PENDING' => 'Tekshiruvda',
    'REJECTED' => 'Rad etilgan',
    _ => 'Holati noma’lum',
  };

  Widget _orderCard(Map<String, dynamic> order, bool enabled) {
    final id = order['id'] as int? ?? 0;
    final status = '${order['status'] ?? ''}';
    final providerUserId =
        (order['provider'] as Map?)?['user_id'] ??
        ((order['provider'] as Map?)?['user'] as Map?)?['id'];
    final isProvider =
        providerUserId != null && providerUserId == func.userMe.value.data?.id;
    final actions = <Widget>[];
    if (isProvider && status == 'NEW') {
      actions.add(
        _action('Qabul qilish', () => _changeOrder(id, 'ACCEPTED'), enabled),
      );
    }
    if (isProvider && status == 'ACCEPTED') {
      actions.add(
        _action(
          'Ishni boshlash',
          () => _changeOrder(id, 'IN_PROGRESS'),
          enabled,
        ),
      );
    }
    if (isProvider && status == 'IN_PROGRESS') {
      actions.add(
        _action(
          'Bajarildi',
          () => _changeOrder(id, 'AWAITING_CUSTOMER_CONFIRMATION'),
          enabled,
        ),
      );
    }
    if (!isProvider && status == 'AWAITING_CUSTOMER_CONFIRMATION') {
      actions.add(
        _action(
          'Yakunlanganini tasdiqlash',
          () => _changeOrder(id, 'COMPLETED'),
          enabled,
        ),
      );
    }
    if (['NEW', 'ACCEPTED'].contains(status)) {
      actions.add(
        _action('Bekor qilish', () => _changeOrder(id, 'CANCELLED'), enabled),
      );
    }
    if (!isProvider &&
        [
          'ACCEPTED',
          'IN_PROGRESS',
          'AWAITING_CUSTOMER_CONFIRMATION',
        ].contains(status)) {
      actions.add(_action('Shikoyat qilish', () => _disputeOrder(id), enabled));
    }
    final reviews = order['reviews'] as List? ?? const [];
    if (!isProvider && status == 'COMPLETED' && reviews.isEmpty) {
      actions.add(_action('Baholash', () => _reviewOrder(id), enabled));
    }
    if (isProvider &&
        status == 'COMPLETED' &&
        order['customer_review'] == null) {
      actions.add(
        _action(
          'Mijozni baholash',
          () => _reviewOrder(id, reviewCustomer: true),
          enabled,
        ),
      );
    }
    final chatRoomId = int.tryParse('${order['chat_room_id'] ?? ''}');
    if (chatRoomId != null) {
      actions.insert(
        0,
        _action('Suhbatni ochish', () async {
          try {
            final room = await api.fetchChatRoom(chatRoomId);
            Get.toNamed(AppRoutes.messagesDetail, arguments: room);
          } catch (e) {
            if (mounted) {
              setState(
                () => error = _errorMessage(e, 'Suhbatni ochib bo‘lmadi.'),
              );
            }
          }
        }, enabled),
      );
    }
    return PremiumCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const CircleAvatar(
                backgroundColor: Color(0xffe6efff),
                child: Icon(Icons.receipt_long_outlined, color: accountBlue),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${order['service_post']?['title'] ?? 'Xizmat buyurtmasi'} · #$id',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text('${order['description'] ?? ''}'),
          const SizedBox(height: 6),
          PremiumStatusBadge(
            label: _orderStatus(status),
            color:
                status == 'COMPLETED'
                    ? AppColors.success
                    : status == 'CANCELLED' || status == 'DISPUTED'
                    ? AppColors.error
                    : AppColors.accentBlue,
          ),
          if (status == 'AWAITING_CUSTOMER_CONFIRMATION')
            Text(
              isProvider
                  ? 'Mijoz xizmat yakunlanganini tasdiqlashi kutilmoqda.'
                  : 'Xizmat bajarilgan bo‘lsa, yakunlanganini tasdiqlang.',
            ),
          if (reviews.isNotEmpty)
            Text('Mijoz bahosi: ${reviews.first['rating']} / 5'),
          if (order['customer_review'] is Map)
            Text(
              'Mutaxassis bahosi: ${order['customer_review']['rating']} / 5',
            ),
          if (order['status_history'] is List &&
              (order['status_history'] as List).isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(
              'Buyurtma bosqichlari: ${(order['status_history'] as List).map((entry) => _orderStatus('${entry['status']}')).join(' → ')}',
              style: Theme.of(context).textTheme.bodySmall,
            ),
          ],
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 8, children: actions),
          ],
        ],
      ),
    );
  }

  Widget _action(String label, VoidCallback onPressed, bool enabled) {
    final primary = {
      'Qabul qilish',
      'Ishni boshlash',
      'Bajarildi',
      'Yakunlanganini tasdiqlash',
      'Baholash',
    }.contains(label);
    return primary
        ? FilledButton(
          onPressed: enabled ? onPressed : null,
          child: Text(label),
        )
        : OutlinedButton(
          onPressed: enabled ? onPressed : null,
          child: Text(label),
        );
  }

  String _orderStatus(String value) => switch (value) {
    'NEW' => 'Yangi',
    'ACCEPTED' => 'Qabul qilindi',
    'IN_PROGRESS' => 'Bajarilmoqda',
    'AWAITING_CUSTOMER_CONFIRMATION' => 'Mijoz tasdig‘i kutilmoqda',
    'COMPLETED' => 'Yakunlandi',
    'CANCELLED' => 'Bekor qilindi',
    'DISPUTED' => 'Shikoyat ko‘rib chiqilmoqda',
    _ => value,
  };
}
