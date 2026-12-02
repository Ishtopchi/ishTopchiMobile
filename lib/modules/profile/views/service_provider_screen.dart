import 'package:flutter/material.dart';
import 'package:dio/dio.dart';
import 'package:get/get.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../controllers/api_controller.dart';
import '../../../controllers/funcController.dart';
import '../../../core/models/post_model.dart';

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
    final districtId =
        int.tryParse('${profile?['district_id'] ?? ''}') ??
        func.userMe.value.data?.district?.id;
    setState(() {
      addingService = true;
      error = null;
      successMessage = null;
    });
    try {
      if (!profileSaved && !await _save()) return;
      final content = '$description\n\nManzil: ${address.text.trim()}';
      if (editingServiceId != null) {
        await api.updateServiceListing(editingServiceId!, {
          'title': name,
          'content': content,
          'service_custom_category': specialty.text.trim(),
          'service_experience_years': experience,
          if (districtId != null) 'district_id': districtId,
        });
      } else {
        final created = await api.createPost(
          {
            'post_type': 'SERVICE',
            'title': name,
            'content': content,
            'service_custom_category': specialty.text.trim(),
            'service_experience_years': experience,
            'service_price_type': 'NEGOTIABLE',
            'is_open': true,
            if (districtId != null) 'district_id': districtId,
          },
          token,
          useServiceApi: true,
        );
        if (!mounted || !created) return;
      }
      serviceName.clear();
      setState(() {
        showServiceForm = false;
        editingServiceId = null;
        successMessage =
            'Xizmatingiz adminga yuborildi. Odatda 10 daqiqa ichida ko‘rib chiqiladi.';
      });
      await _load();
    } catch (e) {
      if (mounted)
        setState(() => error = _errorMessage(e, 'Xizmatni saqlab bo‘lmadi.'));
    } finally {
      if (mounted) setState(() => addingService = false);
    }
  }

  void _editService(Data listing) {
    final parts = (listing.content ?? '').split('\n\nManzil: ');
    setState(() {
      editingServiceId = listing.id;
      serviceName.text = listing.title ?? '';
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
      showServiceForm = true;
      error = null;
    });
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

  Future<void> _changeOrder(int id, String status) async {
    try {
      await api.updateServiceOrder(id, status);
      await _load();
    } catch (e) {
      if (mounted) setState(() => error = e.toString());
    }
  }

  Future<void> _reviewOrder(int id) async {
    var rating = 5;
    final comment = TextEditingController();
    final accepted = await showDialog<bool>(
      context: context,
      builder:
          (context) => StatefulBuilder(
            builder:
                (context, setDialogState) => AlertDialog(
                  title: const Text('Xizmatni baholash'),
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
        await api.submitServiceReview(id, rating, comment.text);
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
                                  ? () => setState(() {
                                    editingServiceId = null;
                                    serviceName.clear();
                                    showServiceForm = true;
                                  })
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
                      TextField(
                        controller: address,
                        enabled: enabled,
                        maxLength: 200,
                        decoration: const InputDecoration(
                          labelText: 'Xizmat ko‘rsatish manzili',
                        ),
                      ),
                      const SizedBox(height: 12),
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
                  ? 'Faol buyurtma bor'
                  : active
                  ? 'Asosiy va Qidiruvda ko‘rinadi'
                  : 'O‘chirilgan',
            ),
            value: active,
            onChanged:
                approved && enabled && !busy && !availabilityUpdating
                    ? (value) => _setListingAvailability(
                      listing,
                      value ? 'AVAILABLE' : 'INACTIVE',
                    )
                    : null,
          ),
          Align(
            alignment: Alignment.centerRight,
            child: TextButton.icon(
              onPressed: enabled ? () => _editService(listing) : null,
              icon: const Icon(LucideIcons.pencil, size: 17),
              label: const Text('Tahrirlash'),
            ),
          ),
        ],
      ),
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
          'Ishni boshlash',
          () => _changeOrder(id, 'IN_PROGRESS'),
          enabled,
        ),
      );
    if (isProvider && status == 'IN_PROGRESS')
      actions.add(
        _action(
          'Yakunlashga yuborish',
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
            Text('Holat: $status'),
            if (order['status_history'] is List &&
                (order['status_history'] as List).isNotEmpty) ...[
              const SizedBox(height: 6),
              Text(
                'Holat tarixi: ${(order['status_history'] as List).map((entry) => '${entry['status']}').join(' → ')}',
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
}
