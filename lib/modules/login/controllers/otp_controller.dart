import 'dart:async';

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:pin_code_fields/pin_code_fields.dart';
import 'package:ishtopchi/core/services/show_toast.dart';

import '../../../controllers/api_controller.dart';

class OtpController extends GetxController {
  final resendAvailable = false.obs;
  final remainingSeconds = 60.obs;
  final isVerifying = false.obs;
  final isResending = false.obs;
  final codeComplete = false.obs;
  final errorMessage = RxnString();

  late final TextEditingController pinTEC;
  late final StreamController<ErrorAnimationType> errorCtrl;
  Timer? _timer;

  @override
  void onInit() {
    super.onInit();
    pinTEC = TextEditingController();
    errorCtrl = StreamController<ErrorAnimationType>();
    startTimer();
  }

  @override
  void onClose() {
    _timer?.cancel();
    pinTEC.dispose();
    errorCtrl.close();
    super.onClose();
  }

  void startTimer() {
    _timer?.cancel();
    resendAvailable.value = false;
    remainingSeconds.value = 60;
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (isClosed) {
        timer.cancel();
      } else if (remainingSeconds.value <= 1) {
        remainingSeconds.value = 0;
        resendAvailable.value = true;
        timer.cancel();
      } else {
        remainingSeconds.value--;
      }
    });
  }

  Future<void> resendCode(String phone) async {
    if (!resendAvailable.value || isResending.value || isVerifying.value)
      return;
    isResending.value = true;
    try {
      final sent = await Get.find<ApiController>().generateOtp(
        phone,
        openVerification: false,
      );
      if (isClosed || !sent) return;
      pinTEC.clear();
      updateCode('');
      startTimer();
      ShowToast.show(
        'Kod yuborildi'.tr,
        'Yangi kod Telegramga yuborildi.'.tr,
        1,
        1,
      );
    } finally {
      if (!isClosed) isResending.value = false;
    }
  }

  void updateCode(String value) {
    codeComplete.value = RegExp(r'^[0-9]{6}$').hasMatch(value);
    errorMessage.value = null;
  }

  Future<void> verifyOtp() async {
    if (!codeComplete.value ||
        isVerifying.value ||
        isResending.value ||
        isClosed)
      return;
    isVerifying.value = true;
    errorMessage.value = null;
    try {
      final error = await Get.find<ApiController>().loginWithOtp(
        otp: pinTEC.text,
      );
      if (!isClosed && error != null) {
        errorMessage.value = error;
        errorCtrl.add(ErrorAnimationType.shake);
      }
    } finally {
      if (!isClosed) isVerifying.value = false;
    }
  }
}
