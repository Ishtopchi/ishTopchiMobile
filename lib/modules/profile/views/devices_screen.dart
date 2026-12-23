import 'account_ui.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import '../../../common/widgets/app_ui.dart';
import '../../../config/theme/app_colors.dart';
import '../../../config/theme/app_theme.dart';
import '../../../controllers/api_controller.dart';
import '../../../controllers/funcController.dart';
import '../../../core/models/devices_model.dart';

/// Hisobga kirgan qurilmalar.
class DevicesScreen extends StatefulWidget {
  const DevicesScreen({super.key});
  @override
  State<DevicesScreen> createState() => _DevicesState();
}

class _DevicesState extends State<DevicesScreen> {
  final apiController = Get.find<ApiController>();
  final funcController = Get.find<FuncController>();
  bool busy = true, failed = false;
  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!busy) setState(() => busy = true);
    await funcController.fetchDeviceInfo();
    final ok = await apiController.fetchDevices();
    if (mounted)
      setState(() {
        busy = false;
        failed = !ok;
      });
  }

  @override
  Widget build(BuildContext context) {
    return AccountPage(
      title: 'Faol seanslar'.tr,
      actions: [
        IconButton(
          tooltip: 'Yangilash'.tr,
          onPressed: busy ? null : _load,
          icon: const Icon(Icons.refresh_rounded),
        ),
      ],
      child:
          busy
              ? const Center(child: CircularProgressIndicator())
              : failed
              ? AppEmptyState(
                icon: LucideIcons.wifiOff,
                title: 'Qurilmalarni yuklab bo‘lmadi',
                actionLabel: 'Qayta urinish',
                onAction: _load,
              )
              : Obx(() {
                if (funcController.devicesModel.value.data == null ||
                    !funcController.devicesModel.value.data!.any(
                      (d) => d.isActive == true,
                    )) {
                  return AppEmptyState(
                    icon: LucideIcons.smartphone,
                    title: 'Faol qurilmalar topilmadi'.tr,
                    actionLabel: 'Qayta yuklash'.tr,
                    onAction: _load,
                  );
                }

                // Joriy qurilma va boshqa qurilmalarni ajratish
                final devices =
                    funcController.devicesModel.value.data!
                        .where((d) => d.isActive == true)
                        .toList()
                      ..sort(
                        (a, b) =>
                            (b.lastLogin ?? "").compareTo(a.lastLogin ?? ""),
                      );
                final currentDevice = devices.firstWhereOrNull(
                  (device) =>
                      (funcController.deviceId.value.isNotEmpty &&
                          device.deviceId == funcController.deviceId.value) ||
                      (funcController.fcmToken.value.isNotEmpty &&
                          device.fcmToken == funcController.fcmToken.value),
                );
                final otherDevices =
                    devices.where((device) => device != currentDevice).toList();

                var step = 0;

                return ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                  children: [
                    AccountHero(
                      Icons.devices_rounded,
                      'Faol qurilmalar · ${devices.length}',
                      'Hisobingizga ulangan qurilmalar va oxirgi kirish vaqti',
                    ),
                    // Joriy qurilma bo'limi
                    if (currentDevice != null) ...[
                      AppSectionLabel(text: 'Joriy qurilma'.tr),
                      AppReveal(
                        delay: AppReveal.step(step++),
                        child: _DeviceCard(
                          device: currentDevice,
                          isCurrentDevice: true,
                          onOpen:
                              () => _showDeviceDialog(
                                context,
                                currentDevice,
                                apiController,
                              ),
                        ),
                      ),
                      const SizedBox(height: 18),
                    ],
                    // Boshqa qurilmalar bo'limi
                    if (otherDevices.isNotEmpty) ...[
                      AppSectionLabel(text: 'Boshqa qurilmalar'.tr),
                      ...otherDevices.map(
                        (device) => AppReveal(
                          delay: AppReveal.step(step++),
                          child: _DeviceCard(
                            device: device,
                            isCurrentDevice: false,
                            onOpen:
                                () => _showDeviceDialog(
                                  context,
                                  device,
                                  apiController,
                                ),
                          ),
                        ),
                      ),
                    ],
                  ],
                );
              }),
    );
  }

  /// Qurilma tafsilotlari va oʻchirish oynasi.
  void _showDeviceDialog(
    BuildContext context,
    DevicesData device,
    ApiController apiController,
  ) {
    final theme = Theme.of(context);

    Get.dialog(
      Dialog(
        insetPadding: const EdgeInsets.symmetric(horizontal: 28),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                device.deviceName ?? 'Noma’lum qurilma'.tr,
                style: theme.textTheme.titleLarge,
              ),
              const SizedBox(height: 16),
              _InfoRow(
                icon: LucideIcons.hash,
                label: 'ID',
                value: device.id?.toString() ?? 'Noma’lum'.tr,
              ),
              _InfoRow(
                icon: LucideIcons.smartphone,
                label: 'Model'.tr,
                value: device.deviceModel ?? 'Noma’lum'.tr,
              ),
              _InfoRow(
                icon:
                    device.platform == 'Android'
                        ? LucideIcons.tablet
                        : LucideIcons.apple,
                label: 'Platforma'.tr,
                value: device.platform ?? 'Noma’lum'.tr,
              ),
              _InfoRow(
                icon: LucideIcons.clock,
                label: 'Oxirgi kirish'.tr,
                value: device.lastLogin?.split('T')[0] ?? 'Noma’lum'.tr,
              ),
              _InfoRow(
                icon: LucideIcons.circleCheck,
                label: 'Faol'.tr,
                value: device.isActive == true ? 'Ha'.tr : 'Yo‘q'.tr,
                valueColor:
                    device.isActive == true ? AppColors.green : AppColors.red,
              ),
              if (device.deviceId != funcController.deviceId.value)
                Text(
                  'Qurilmani ro‘yxatdan o‘chirish ochiq seansni tugatmaydi.'.tr,
                  style: theme.textTheme.bodySmall,
                ),
              const SizedBox(height: 18),
              Wrap(
                alignment: WrapAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: Text('Yopish'.tr),
                  ),
                  const SizedBox(width: 8),
                  if (device.id != null &&
                      device.deviceId != funcController.deviceId.value &&
                      (funcController.fcmToken.value.isEmpty ||
                          device.fcmToken != funcController.fcmToken.value))
                    FilledButton(
                      onPressed: () {
                        apiController.deleteDevice(device.id!);
                        Navigator.of(context).pop();
                      },
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.red,
                        foregroundColor: AppColors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(
                            AppTheme.radiusControl,
                          ),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 14,
                        ),
                      ),
                      child: Text('Qurilmani o‘chirish'.tr),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bitta qurilma kartasi.
class _DeviceCard extends StatelessWidget {
  const _DeviceCard({
    required this.device,
    required this.isCurrentDevice,
    required this.onOpen,
  });

  final DevicesData device;
  final bool isCurrentDevice;

  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final muted = colors.onSurface.withValues(alpha: 0.6);
    final radius = BorderRadius.circular(AppTheme.radiusCard);
    final active = device.isActive == true;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: theme.cardTheme.color ?? colors.surfaceContainer,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onOpen,
          child: Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: radius,
              border: Border.all(
                // Joriy qurilma urgʻu konturi bilan ajralib turadi.
                color:
                    isCurrentDevice
                        ? colors.primary.withValues(alpha: 0.35)
                        : colors.onSurface.withValues(alpha: 0.08),
                width: isCurrentDevice ? 1.4 : 1,
              ),
            ),
            child: Column(
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: colors.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        device.platform == 'Android'
                            ? LucideIcons.tablet
                            : LucideIcons.apple,
                        size: 19,
                        color: colors.primary,
                      ),
                    ),
                    const SizedBox(width: 13),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  device.deviceName ?? 'Noma’lum qurilma'.tr,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: theme.textTheme.titleSmall,
                                ),
                              ),
                              if (isCurrentDevice) ...[
                                const SizedBox(width: 8),
                                _Badge(text: 'Joriy'.tr),
                              ],
                            ],
                          ),
                          const SizedBox(height: 3),
                          Text(
                            device.deviceModel ?? 'Noma’lum model'.tr,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.bodySmall?.copyWith(
                              fontSize: 12.5,
                              color: muted,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                active ? 'Faol'.tr : 'Faol emas'.tr,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color:
                                      active ? AppColors.green : AppColors.red,
                                ),
                              ),
                              if (device.lastLogin != null)
                                Text(
                                  device.lastLogin!.split('T').first,
                                  style: theme.textTheme.bodySmall?.copyWith(
                                    color: muted,
                                  ),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: onOpen,
                      icon: Icon(
                        LucideIcons.chevronRight,
                        color: muted,
                        size: 19,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Kichik yorliq.
class _Badge extends StatelessWidget {
  const _Badge({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: colors.primary.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w600,
          color: colors.primary,
        ),
      ),
    );
  }
}

/// Oynadagi bitta maʼlumot qatori.
class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.icon,
    required this.label,
    required this.value,
    this.valueColor,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color? valueColor;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          Icon(icon, size: 16, color: colors.onSurface.withValues(alpha: 0.5)),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                ),
                Text(
                  value,
                  style: theme.textTheme.bodySmall?.copyWith(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: valueColor ?? colors.onSurface,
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
