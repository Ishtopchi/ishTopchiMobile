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

class ServiceProviderScreen extends StatefulWidget {
  const ServiceProviderScreen({super.key});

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
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
      authenticationRequired = false;
    });
    try {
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
    if (mounted)
      setState(() {
        loading = false;
      });
  }

  Future<void> _selectServiceRegion(int? id, {int? districtId}) async {
    setState(() {
      serviceRegionId = id;
      serviceDistrictId = districtId;
      districts = [];
    });
    if (id == null) return;
    final loaded = await api.fetchDistricts(id);
    if (mounted && serviceRegionId == id) setState(() => districts = loaded);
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
      if (mounted)
        setState(() => error = 'Ish namunasi 5 MB dan kichik bo‘lsin.');
      return;
    }
    if (mounted)
      setState(() {
        workSample = image;
        workSamplePreview = bytes;
        existingWorkSampleUrl = null;
      });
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
        (editingServiceId == null && serviceListings.length >= 2))
      return;
    final name = serviceName.text.trim();
    if (name.isEmpty) {
      setState(() => error = 'Xizmat nomini kiriting.');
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
    final experience = int.tryParse(years.text.trim());
    if (specialty.text.trim().isEmpty ||
        description.isEmpty ||
        experience == null ||
        experience < 0 ||
        experience > 80 ||
        address.text.trim().isEmpty) {
      setState(
        () => error = 'Mutaxassislik, tavsif, tajriba va manzilni to‘ldiring.',
      );
      return;
    }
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
      final content = '$description\n\nManzil: ${address.text.trim()}';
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
          if (workSampleUrl != null) 'picture_url': workSampleUrl,
          'service_custom_category': specialty.text.trim(),
          'service_experience_years': experience,
          'service_scope': serviceScope,
          if (serviceRegionId != null) 'service_region_id': serviceRegionId,
          if (serviceScope == 'DISTRICT') 'district_id': serviceDistrictId,
        });
      } else {
        final created = await api.createPost(
          {
            'post_type': 'SERVICE',
            'title': name,
            'content': content,
            if (workSampleUrl != null) 'picture_url': workSampleUrl,
            'service_custom_category': specialty.text.trim(),
            'service_experience_years': experience,
            'service_price_type': 'NEGOTIABLE',
            'is_open': true,
            'service_scope': serviceScope,
            if (serviceRegionId != null) 'service_region_id': serviceRegionId,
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
                    api.lastPostError ??
                    'Xizmat saqlanmadi. Qayta urinib ko‘ring.',
          );
          return;
        }
      }
      serviceName.clear();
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
      workSample = null;
      workSamplePreview = null;
      existingWorkSampleUrl = listing.pictureUrl;
      specialty.text =
          listing.serviceCustomCategory ??
          profile?['specialty']?.toString() ??
          '';
      bio.text = parts.first;
      address.text =
          parts.length > 1
              ? parts.last
              : profile?['service_address']?.toString() ?? '';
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
      if (mounted)
        setState(
          () => error = _errorMessage(e, 'Xizmat holatini saqlab bo‘lmadi.'),
        );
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
      if (mounted)
        setState(
          () => error = _errorMessage(exception, 'Xizmatni o‘chirib bo‘lmadi.'),
        );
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
    return Scaffold(
      appBar: AppBar(title: const Text('Xizmat profilim')),
      body:
          loading
              ? const Center(child: CircularProgressIndicator())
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
                    if (error != null) _notice(colors, error!, isError: true),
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
                    Row(
                      children: [
                        _sectionTitle('Xizmatlarim'),
                        const Spacer(),
                        Text('${serviceListings.length} / 2'),
                      ],
                    ),
                    for (final listing in serviceListings)
                      _serviceSwitch(listing, enabled),
                    if (!showServiceForm && serviceListings.length < 2)
                      Align(
                        alignment: Alignment.centerLeft,
                        child: OutlinedButton.icon(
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
                                        func.userMe.value.data?.district?.id;
                                    setState(() {
                                      editingServiceId = null;
                                      serviceName.clear();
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
                    if (showServiceForm) ...[
                      const SizedBox(height: 18),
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
                        controller: specialty,
                        enabled: enabled,
                        maxLength: 120,
                        decoration: const InputDecoration(
                          labelText: 'Mutaxassislik',
                          hintText: 'Masalan, santexnik',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: bio,
                        enabled: enabled,
                        maxLines: 4,
                        maxLength: 3000,
                        decoration: const InputDecoration(
                          labelText: 'O‘zingiz haqingizda',
                        ),
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: years,
                        enabled: enabled,
                        keyboardType: TextInputType.number,
                        maxLength: 2,
                        decoration: const InputDecoration(
                          labelText: 'Tajriba (yil)',
                        ),
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<String>(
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
                      if (serviceScope == 'DISTRICT') ...[
                        const SizedBox(height: 10),
                        DropdownButtonFormField<int>(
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
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                          onChanged:
                              (id) => setState(() => serviceDistrictId = id),
                        ),
                      ],
                      const SizedBox(height: 10),
                      TextField(
                        controller: address,
                        enabled: enabled,
                        maxLength: 200,
                        decoration: const InputDecoration(
                          labelText: 'Xizmat ko‘rsatish manzili',
                        ),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        onPressed:
                            enabled && !addingService ? _pickWorkSample : null,
                        icon: const Icon(Icons.add_photo_alternate_outlined),
                        label: const Text('Ish namunasini qo‘shish'),
                      ),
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
                                : () => setState(() => showServiceForm = false),
                        child: const Text('Bekor qilish'),
                      ),
                    ],
                    const SizedBox(height: 22),
                    Row(
                      children: [
                        _sectionTitle('Buyurtmalarim'),
                        const Spacer(),
                        IconButton(
                          onPressed: enabled ? _load : null,
                          icon: const Icon(LucideIcons.refreshCw),
                        ),
                      ],
                    ),
                    if (orders.isEmpty)
                      const Card(
                        child: Padding(
                          padding: EdgeInsets.all(18),
                          child: Text('Hozircha buyurtmalar yo‘q.'),
                        ),
                      ),
                    ...orders.map((order) => _orderCard(order, enabled)),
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
    return Card(
      child: Column(
        children: [
          SwitchListTile(
            secondary: const Icon(LucideIcons.wrench),
            title: Text(listing.title ?? 'Xizmat'),
            subtitle: Text(
              !approved
                  ? _serviceListingStatus(listing.status)
                  : busy
                  ? 'Bandman'
                  : active
                  ? 'Asosiy va Qidiruvda ko‘rinadi'
                  : 'O‘chirilgan',
            ),
            value: active || busy,
            onChanged:
                approved && enabled && !availabilityUpdating
                    ? (value) => _setListingAvailability(
                      listing,
                      value ? 'AVAILABLE' : 'INACTIVE',
                    )
                    : null,
          ),
          if (approved)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Row(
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
            ),
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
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
    if (isProvider && status == 'NEW')
      actions.add(
        _action('Qabul qilish', () => _changeOrder(id, 'ACCEPTED'), enabled),
      );
    if (isProvider && status == 'ACCEPTED')
      actions.add(
        _action(
          'Bajarildi',
          () => _changeOrder(id, 'AWAITING_CUSTOMER_CONFIRMATION'),
          enabled,
        ),
      );
    if (isProvider && status == 'IN_PROGRESS')
      actions.add(
        _action(
          'Bajarildi',
          () => _changeOrder(id, 'AWAITING_CUSTOMER_CONFIRMATION'),
          enabled,
        ),
      );
    if (!isProvider && status == 'AWAITING_CUSTOMER_CONFIRMATION')
      actions.add(
        _action(
          'Yakunlanganini tasdiqlash',
          () => _changeOrder(id, 'COMPLETED'),
          enabled,
        ),
      );
    if (['NEW', 'ACCEPTED'].contains(status))
      actions.add(
        _action('Bekor qilish', () => _changeOrder(id, 'CANCELLED'), enabled),
      );
    if (!isProvider &&
        [
          'ACCEPTED',
          'IN_PROGRESS',
          'AWAITING_CUSTOMER_CONFIRMATION',
        ].contains(status))
      actions.add(_action('Shikoyat qilish', () => _disputeOrder(id), enabled));
    final reviews = order['reviews'] as List? ?? const [];
    if (!isProvider && status == 'COMPLETED' && reviews.isEmpty)
      actions.add(_action('Baholash', () => _reviewOrder(id), enabled));
    if (isProvider && status == 'COMPLETED' && order['customer_review'] == null)
      actions.add(
        _action(
          'Mijozni baholash',
          () => _reviewOrder(id, reviewCustomer: true),
          enabled,
        ),
      );
    final chatRoomId = int.tryParse('${order['chat_room_id'] ?? ''}');
    if (chatRoomId != null) {
      actions.insert(
        0,
        _action('Suhbatni ochish', () async {
          try {
            final room = await api.fetchChatRoom(chatRoomId);
            Get.toNamed(AppRoutes.messagesDetail, arguments: room);
          } catch (e) {
            if (mounted)
              setState(
                () => error = _errorMessage(e, 'Suhbatni ochib bo‘lmadi.'),
              );
          }
        }, enabled),
      );
    }
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${order['service_post']?['title'] ?? 'Xizmat buyurtmasi'} · #$id',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text('${order['description'] ?? ''}'),
            const SizedBox(height: 6),
            Text('Holat: ${_orderStatus(status)}'),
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
      ),
    );
  }

  Widget _action(String label, VoidCallback onPressed, bool enabled) =>
      OutlinedButton(onPressed: enabled ? onPressed : null, child: Text(label));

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
