import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:sign_in_with_apple/sign_in_with_apple.dart';
import '../../../controllers/api_controller.dart';
import '../../../controllers/funcController.dart';
import '../../../core/services/show_toast.dart';
import '../views/phone_screen.dart';

class LoginController extends GetxController {
  final isLoading = false.obs;
  final errorMessage = RxnString();

  final ApiController _apiController = ApiController();
  final FuncController funcController = Get.put(FuncController());

  Future<void> signInWithGoogle() async {
    if (isLoading.value) return;
    errorMessage.value = null;
    isLoading.value = true;
    final isIOS = GetPlatform.isIOS;
    const webClientId =
        '331143083816-4rh26gtkt9d5f10t05i75udvnbhus85e.apps.googleusercontent.com';
    const iosClientId =
        '331143083816-kir3q80qqfi63k3ons61ak2sat8n8pdj.apps.googleusercontent.com';
    final googleSignIn = GoogleSignIn(
      scopes: ['email', 'profile'],
      clientId: isIOS ? iosClientId : null,
      serverClientId: isIOS ? iosClientId : webClientId,
    );
    try {
      final googleUser = await googleSignIn.signIn();
      if (googleUser == null) return;
      final idToken = (await googleUser.authentication).idToken;
      if (idToken == null || idToken.isEmpty) {
        errorMessage.value = 'Google tasdiqlash tokenini qaytarmadi. Hisobni qayta tanlang.';
        ShowToast.show(
          'Xatolik'.tr,
          'Google tasdiqlash tokenini qaytarmadi.'.tr,
          3,
          1,
        );
        return;
      }
      errorMessage.value = await _apiController.sendGoogleIdToken(
        idToken, isIOS ? 'IOS' : 'WEB');
    } on PlatformException catch (error) {
      final message =
          error.code == GoogleSignIn.kNetworkError
              ? 'Google bilan bog‘lanib bo‘lmadi. Internetni tekshiring.'
              : 'Google orqali kirish bajarilmadi (${error.code}).';
      ShowToast.show('Xatolik'.tr, message.tr, 3, 1);
      errorMessage.value = message;
    } catch (_) {
      ShowToast.show(
        'Xatolik'.tr,
        'Google orqali kirish bajarilmadi.'.tr,
        3,
        1,
      );
      errorMessage.value =
          'Google orqali kirish bajarilmadi. Internetni tekshirib, hisobni qayta tanlang.';
    } finally {
      isLoading.value = false;
    }
  }

  Future<void> signInWithTelegram() async {
    Get.to(PhoneScreen());
    //Get.to(RegisterScreen());
  }

  Future<void> signInWithApple() async {
    isLoading.value = true;
    try {
      // Fetch device info
      await funcController.fetchDeviceInfo();

      final credential = await SignInWithApple.getAppleIDCredential(
        scopes: [
          AppleIDAuthorizationScopes.email,
          AppleIDAuthorizationScopes.fullName,
        ],
      );
      var fullName =
          '${credential.givenName ?? ''} ${credential.familyName ?? ''}';
      if (credential.identityToken != null) {
        await _apiController.sendAppleIdToken(
          credential.identityToken!,
          'IOS',
          fullName,
          funcController.fcmToken.value,
          funcController.deviceId.value,
          funcController.platform.value,
          funcController.deviceName.value,
        );
      } else {
        print("Apple Sign-In: identityToken null qaytdi!");
      }
    } catch (e) {
      print('Apple orqali kirishda xatolik yuz berdi.');
    } finally {
      isLoading.value = false;
    }
  }
}
