import '../core/utils/home_search.dart';
import 'dart:convert';

import 'dart:io';
import 'package:dio/dio.dart';
import 'package:flutter/widgets.dart';
import 'package:get/get.dart' hide FormData, MultipartFile;
import 'package:image_picker/image_picker.dart';
import 'package:ishtopchi/core/services/show_toast.dart';
import '../config/routes/app_routes.dart';
import '../core/models/devices_model.dart';
import '../core/models/me_post_model.dart';
import '../core/models/me_stats.dart';
import '../core/models/message_model.dart';
import '../core/models/post_model.dart';
import '../core/models/resumes_model.dart';
import '../core/models/worker_page.dart';
import '../core/models/user_me.dart' hide Data;
import '../core/models/wish_list.dart';
import '../core/models/chat_rooms.dart' hide Data, Meta;
import '../core/models/notification_model.dart';
import '../modules/login/views/otp_verification_screen.dart';
import '../modules/main/views/blocked_screen.dart';
import '../modules/profile/views/edit_profile_screen.dart';
import 'funcController.dart';

class ApiController extends GetxController {
  String? lastPostError;

  /// Independent public lookup, without changing feed filters or pagination.
  Future<List<Data>> assistantLookup(String type, String query) async {
    if (type == 'SERVICE' && !serviceApiEnabled) {
      throw StateError('Service unavailable');
    }
    final page = await _areaPage([
      {
        'page': 1,
        'limit': 8,
        'post_type': type,
        if (type == 'SERVICE') 'service_availability': 'AVAILABLE',
        if (query.isNotEmpty) 'search': query,
      },
    ], type);
    return page.items;
  }

  Future<Map<String, dynamic>> fetchAiChat() async {
    final response = await _dio.get(
      '$_baseUrl/ai/chat/messages',
      options: Options(headers: _serviceAuthHeaders),
    );
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<Map<String, dynamic>> sendAiChat(String message) async {
    final response = await _dio.post(
      '$_baseUrl/ai/chat/messages',
      data: {'message': message},
      options: Options(headers: _serviceAuthHeaders),
    );
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<void> clearAiChat() async {
    await _dio.delete(
      '$_baseUrl/ai/chat/messages',
      options: Options(headers: _serviceAuthHeaders),
    );
  }

  static const bool serviceApiEnabled = bool.fromEnvironment(
    'ISHTOPCHI_SERVICE_API_ENABLED',
    defaultValue: true,
  );

  static const String _baseUrl = String.fromEnvironment(
    'ISHTOPCHI_API_BASE_URL',
    defaultValue: 'https://ishtopchi.uz/api',
  );
  // Local and staging builds can override the service API independently.
  static const String _serviceBaseUrl = String.fromEnvironment(
    'ISHTOPCHI_SERVICE_API_BASE_URL',
    defaultValue: _baseUrl,
  );

  Map<String, String> get _serviceAuthHeaders {
    final token = funcController.getToken()?.trim() ?? '';
    if (token.isEmpty) {
      throw StateError('Kirish muddati tugagan. Qayta kiring.');
    }
    return {'Authorization': 'Bearer $token'};
  }

  final Dio _dio = Dio(
    BaseOptions(
      connectTimeout: const Duration(seconds: 15),
      receiveTimeout: const Duration(seconds: 15),
    ),
  );

  final FuncController funcController = Get.find<FuncController>();
  int _postRequestRevision = 0;

  Future<String?> uploadImage(
    Object image,
    String? token, {
    bool useServiceApi = false,
  }) async {
    try {
      final String fileName =
          image is XFile
              ? image.name
              : image is File
              ? image.path.split('/').last
              : 'upload';
      final multipartFile =
          image is XFile
              ? MultipartFile.fromBytes(
                await image.readAsBytes(),
                filename: fileName,
              )
              : image is File
              ? await MultipartFile.fromFile(image.path, filename: fileName)
              : throw ArgumentError.value(image, 'image', 'Unsupported image');
      final formData = FormData.fromMap({'file': multipartFile});
      final response = await _dio.post(
        '${useServiceApi ? _serviceBaseUrl : _baseUrl}/upload/image',
        data: formData,
        options: Options(
          sendTimeout: const Duration(seconds: 60),
          receiveTimeout: const Duration(seconds: 60),
          headers: {
            'accept': 'application/json',
            'Authorization': 'Bearer $token',
            'Content-Type': 'multipart/form-data',
          },
        ),
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        final dynamic payload = response.data;
        final dynamic url =
            payload is Map
                ? (payload['url'] ??
                    (payload['data'] is Map ? payload['data']['url'] : null))
                : null;
        if (url is String && url.isNotEmpty) return url;
        debugPrint('❌ uploadImage: server javobida URL yo‘q: $payload');
        return null;
      } else {
        ShowToast.show(
          'Xatolik',
          'Rasm serverga yuklashda xatolik yuz berdi',
          3,
          1,
        );
        debugPrint('❌ uploadImage xatolik: ${response.statusCode}');
        return null;
      }
    } on DioException catch (e) {
      ShowToast.show(
        'Xatolik',
        _apiErrorMessage(
          e.response?.data,
          e.response?.statusCode,
          'Rasm yuklanmadi. Internetni tekshirib, qayta urinib ko‘ring.',
        ),
        3,
        1,
      );
      debugPrint('❌ uploadImage exception: $e');
      return null;
    } catch (e) {
      ShowToast.show('Xatolik', 'Rasm yuklanmadi. Qayta urinib ko‘ring.', 3, 1);
      debugPrint('❌ uploadImage exception: $e');
      return null;
    }
  }

  // Viloyatlarni olish
  Future<List<Map<String, dynamic>>> fetchRegions() async {
    try {
      final response = await _dio.get(
        '$_baseUrl/regions',
        queryParameters: {'page': 1, 'limit': 1000},
      );

      if (response.statusCode == 200) {
        return _extractListItems(response.data);
      } else {
        throw Exception('Viloyatlarni olishda xatolik: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('fetchRegions xatolik: $e');
      return [];
    }
  }

  /// The district endpoint includes each district's parent region.
  Future<List<Map<String, dynamic>>> assistantDistricts() async {
    try {
      final response = await _dio.get(
        '$_baseUrl/districts',
        queryParameters: {'page': 1, 'limit': 1000},
      );
      return _extractListItems(response.data);
    } catch (_) {
      return [];
    }
  }

  // Tumanlarni olish (region_id bo‘yicha)
  Future<List<Map<String, dynamic>>> fetchDistricts(int regionId) async {
    try {
      final response = await _dio.get(
        '$_baseUrl/districts',
        queryParameters: {'region_id': regionId, 'page': 1, 'limit': 1000},
      );
      if (response.statusCode == 200) {
        return _extractListItems(response.data);
      } else {
        throw Exception('Tumanlarni olishda xatolik: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('fetchDistricts xatolik: $e');
      return [];
    }
  }

  /// API kolleksiyalari turli javob shakllarida kelishi mumkin:
  /// `data: []`, `data: {items: []}` yoki to‘g‘ridan-to‘g‘ri `items: []`.
  /// Viloyat va tuman maydonlari bularning barchasini bir xil o‘qiydi.
  List<Map<String, dynamic>> _extractListItems(dynamic body) {
    dynamic value = body;
    if (value is Map) {
      value = value['data'] ?? value;
      if (value is Map) {
        value =
            value['items'] ??
            value['results'] ??
            value['regions'] ??
            value['districts'];
      }
    }
    if (value is! List) return <Map<String, dynamic>>[];
    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList(growable: false);
  }

  Future<String?> sendGoogleIdToken(String idToken, String platform) async {
    try {
      final response = await _dio.post(
        '$_baseUrl/oauth/google',
        options: Options(
          headers: {'accept': '*/*', 'Content-Type': 'application/json'},
        ),
        data: {'idToken': idToken, 'platform': platform},
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        final accessToken = response.data['data']['token']['access_token'];
        await funcController.saveToken(accessToken);
        funcController.checkAndHandleDevice();
        getMe();
        debugPrint('Access token saqlandi.');
        Get.offNamed(AppRoutes.main);
        return null;
      } else {
        debugPrint('Google orqali kirishda xato: ${response.statusCode}');
        throw Exception('API xatosi: ${response.statusCode}');
      }
    } on DioException catch (error) {
      final status = error.response?.statusCode;
      final message =
          status == null
              ? 'Internetni tekshiring va Google orqali qayta kirib ko‘ring.'
              : status >= 500
              ? 'Kirish serverida vaqtinchalik xatolik bor. Birozdan keyin qayta urinib ko‘ring.'
              : 'Google kirishi tasdiqlanmadi. Google hisobingizni tanlab qayta urinib ko‘ring ($status).';
      ShowToast.show('Xatolik'.tr, message.tr, 3, 1);
      return message;
    }
  }

  Future<void> sendAppleIdToken(
    String idToken,
    String platform,
    String fullName,
    String fcmToken,
    String deviceId,
    String devicePlatform,
    String deviceName,
  ) async {
    debugPrint('Platform: $platform');
    debugPrint('Device Platform: $devicePlatform');
    try {
      //final response = await _dio.post('$_baseUrl/oauth/apple', options: Options(headers: {'accept': '*/*', 'Content-Type': 'application/json'}), data: {'idToken': idToken, 'platform': platform});
      final response = await _dio.post(
        '$_baseUrl/oauth/apple',
        options: Options(
          headers: {
            'accept': '*/*',
            'Content-Type': 'application/json',
            'Authorization': 'Bearer ${funcController.globalToken.value}',
          },
        ),
        data: {
          'idToken': idToken,
          'platform': platform,
          'fullName': fullName,
          'fcmToken': fcmToken,
          'deviceId': deviceId,
          'devicePlatform': devicePlatform,
          'deviceName': deviceName,
        },
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        final accessToken = response.data['data']['token']['access_token'];
        await funcController.saveToken(accessToken);
        funcController.checkAndHandleDevice();
        getMe();
        debugPrint('Access token saqlandi.');
        Get.offNamed(AppRoutes.main);
      } else {
        debugPrint('Apple orqali kirishda xato: ${response.statusCode}');
        throw Exception('API xatosi: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('Apple orqali kirish so‘rovi bajarilmadi.');
      //throw Exception('API so‘rovi xatosi: $error');
      int? statusCode;
      statusCode = e is DioError ? e.response?.statusCode : null;
      if (statusCode == 401) {
        ShowToast.show('Xatolik', e.toString(), 3, 1);
      } else {
        ShowToast.show('Xatolik', e.toString(), 3, 1);
      }
    }
  }

  Future<String> requestPhoneLink(String phone) async {
    final response = await _dio.post(
      '$_baseUrl/otp-based-auth/link-phone/request',
      data: {'phoneNumber': phone},
      options: Options(headers: _serviceAuthHeaders),
    );
    final body = response.data;
    final fingerprint = body is Map ? body['data'] : body;
    if (fingerprint is! String || fingerprint.isEmpty) {
      throw const FormatException('Tasdiqlash so‘rovi qaytmadi.');
    }
    return fingerprint;
  }

  Future<void> confirmPhoneLink(
    String phone,
    String code,
    String fingerprint,
  ) async {
    await _dio.post(
      '$_baseUrl/otp-based-auth/link-phone/confirm',
      data: {'phone_number': phone, 'otp': code, 'fingerprint': fingerprint},
      options: Options(headers: _serviceAuthHeaders),
    );
    await getMe();
  }

  Future<void> getMe() async {
    final session = funcController.globalToken.value;
    try {
      final response = await _dio.get(
        '$_baseUrl/user/me',
        options: Options(
          headers: {
            'accept': 'application/json',
            'Authorization': 'Bearer ${funcController.globalToken.value}',
          },
        ),
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        final data = response.data;
        if (session != funcController.globalToken.value) return;
        funcController.setUserMe(UserMe.fromJson(data));
        // Load the feed after the profile so its district can be used as
        // the default location filter.
        fetchPosts();
        fetchWishlist();
        if (funcController.userMe.value.data?.firstName == 'DEFAULT_NAME') {
          debugPrint('DEFAULT_NAME');
          Get.to(
            () => EditProfileScreen(),
            transition: Transition.fadeIn,
            duration: const Duration(seconds: 1),
          );
        }
        if (funcController.userMe.value.data?.isBlocked == true) {
          debugPrint('BLOCKED');
          Get.offAll(
            () => const BlockedScreen(),
            transition: Transition.fadeIn,
            duration: const Duration(seconds: 1),
          );
        }
      } else {
        String errorMessage;
        switch (response.statusCode) {
          case 400:
            errorMessage = 'Tizimga kirishda xato: ruxsat yo‘q';
            break;
          case 401:
            errorMessage = 'Tizimga kirishda xato: ruxsat yo‘q';
            break;
          case 404:
            errorMessage = 'Foydalanuvchi topilmadi';
            break;
          case 500:
            errorMessage = 'Serverda xato yuz berdi';
            break;
          default:
            errorMessage = 'Noma’lum xato: ${response.statusCode}';
        }
        debugPrint('getMe xatosi: ${response.statusCode}');
        ShowToast.show('Xatolik', errorMessage, 2, 1);
      }
    } catch (e) {
      String errorMessage = 'Noma’lum xato yuz berdi';
      int? statusCode;
      if (e is DioException && e.response != null) {
        statusCode = e.response?.statusCode;
        if (statusCode == 404) {
          errorMessage = 'Foydalanuvchi topilmadi';
          await funcController.deleteToken();
          Navigator.of(Get.context!).pop();
          Get.offAllNamed('/login');
        }
      } else {
        debugPrint('getMe umumiy xatosi: $e');
      }
      ShowToast.show('Xatolik', errorMessage, 2, 1);
    }
  }

  Future<bool> generateOtp(
    String phoneNumber, {
    bool openVerification = true,
  }) async {
    //debugPrint('Phone number: $phoneNumber');
    try {
      final response = await _dio.post(
        '$_baseUrl/otp-based-auth/generate-otp',
        data: {'phoneNumber': '+998$phoneNumber'},
        options: Options(
          headers: {'accept': '*/*', 'Content-Type': 'application/json'},
        ),
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        final body = response.data;
        final fingerprint = body is Map ? body['data'] : body;
        if (fingerprint is! String || fingerprint.trim().isEmpty) {
          ShowToast.show(
            'Xatolik'.tr,
            'Serverdan tasdiqlash ma’lumoti olinmadi.'.tr,
            3,
            1,
          );
          return false;
        }
        funcController.setOtpToken(fingerprint.trim(), phoneNumber);
        if (openVerification) {
          Get.to(
            () => OtpVerificationScreen(phone: phoneNumber.trim()),
            transition: Transition.fadeIn,
          );
        }
        return true;
      } else {
        debugPrint('OTP yuborishda xatolik: ${response.statusCode}');
        return false;
      }
    } on DioException catch (error) {
      final status = error.response?.statusCode;
      final message =
          status == null
              ? 'Internetni tekshiring va kodni qayta yuborib ko‘ring.'
              : status >= 500
              ? 'Kirish serverida vaqtinchalik xatolik bor. Birozdan keyin kodni qayta so‘rang.'
              : 'Telegramga kod yuborilmadi. Raqamni tekshirib qayta urinib ko‘ring ($status).';
      ShowToast.show('Xatolik'.tr, message.tr, 3, 1);
      return false;
    }
  }

  Future<String?> loginWithOtp({required String otp}) async {
    final fingerprint = funcController.getOtpToken();
    final phone = funcController.getOtpPhone();
    if (fingerprint.isEmpty) return 'Avval yangi kod so‘rang.';
    try {
      final response = await _dio.post(
        '$_baseUrl/otp-based-auth/login',
        data: json.encode({
          "phone_number": phone,
          "otp": otp,
          "fingerprint": fingerprint,
        }),
        options: Options(
          headers: {'accept': '*/*', 'Content-Type': 'application/json'},
        ),
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        final body = response.data;
        final session = body is Map ? (body['data'] ?? body) : null;
        final credentials = session is Map ? session['token'] : null;
        final token = credentials is Map ? credentials['access_token'] : null;
        if (token is! String || token.isEmpty) {
          return 'Server kirish ma’lumotini qaytarmadi.';
        }
        await funcController.saveToken(token);
        funcController.clearOtp();
        // The server can register the device once the new account exists.
        funcController.checkAndHandleDevice();
        final user = session is Map ? session['user'] : null;
        final meta = body is Map ? body['meta'] : null;
        final firstName =
            user is Map ? user['first_name']?.toString().trim() ?? '' : '';
        final lastName =
            user is Map ? user['last_name']?.toString().trim() ?? '' : '';
        final hasDistrict =
            user is Map &&
            user['district'] != null &&
            user['district'] != false;
        final needsProfileCompletion =
            (meta is Map && meta['is_first_login'] == true) ||
            firstName.isEmpty ||
            firstName.toUpperCase() == 'DEFAULT_NAME' ||
            lastName.isEmpty ||
            !hasDistrict;

        if (needsProfileCompletion) {
          Get.offAllNamed(AppRoutes.register);
        } else {
          Get.offAllNamed(AppRoutes.main);
          getMe();
        }
        return null;
      }
      return 'Kirish so‘rovi bajarilmadi (${response.statusCode}).';
    } on DioException catch (error) {
      final status = error.response?.statusCode;
      final body = error.response?.data;
      final message = body is Map ? body['message'] : null;
      if (status == 400 && message == 'Invalid OTP') {
        return 'Kod qabul qilinmadi. Telegramdagi oxirgi kodni kiriting yoki yangi kod so‘rang.';
      }
      if (status == 429)
        return 'Urinishlar ko‘payib ketdi. Birozdan keyin urinib ko‘ring.';
      if (status == null)
        return 'Kirish serveriga ulanib bo‘lmadi. Internetni tekshiring va qayta urinib ko‘ring.';
      if (status >= 500)
        return 'Kirish serverida vaqtinchalik xatolik bor. Birozdan keyin qayta urinib ko‘ring. Kod muddati tugasa, yangisini so‘rang.';
      return 'Kirish so‘rovi bajarilmadi ($status).';
    } catch (_) {
      return 'Kirishni yakunlab bo‘lmadi. Qayta urinib ko‘ring.';
    }
  }

  Future<String?> completeRegistration({
    required String firstName,
    required String lastName,
    required int districtId,
    required String birthDate,
    required String gender,
    required XFile? image,
  }) async {
    final accessToken = funcController.getToken()?.trim() ?? '';
    try {
      if (accessToken.isEmpty) {
        return 'Kirish sessiyasi topilmadi. Telefon raqami va SMS kodi bilan qayta kiring.';
      }
      String? imageUrl;
      if (image != null) {
        imageUrl = await uploadImage(image, accessToken);
        if (imageUrl == null) {
          debugPrint('❌ Rasm yuklashda muammo bo‘ldi');
          return 'Rasmni serverga yuklab bo‘lmadi.';
        }
      }
      final Map<String, dynamic> data = {
        'first_name': firstName,
        'last_name': lastName,
        'district_id': districtId,
        'birth_date': birthDate,
        'gender': gender == '1' ? 'MALE' : 'FEMALE',
      };
      if (imageUrl != null) {
        data['profile_picture'] = imageUrl;
      }
      final response = await _dio.post(
        '$_baseUrl/otp-based-auth/complete-registration',
        data: data,
        options: Options(
          headers: {
            'accept': '*/*',
            'Authorization': 'Bearer $accessToken',
            'Content-Type': 'application/json',
          },
        ),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        debugPrint('✅ Ro‘yxatdan o‘tish yakunlandi.');
        funcController.setBarIndex(4);
        Get.offAllNamed(AppRoutes.main);
        return null;
      } else {
        debugPrint('❌ completeRegistration xatolik: ${response.statusCode}');
        return _apiErrorMessage(
          response.data,
          response.statusCode,
          'Profilni saqlab bo‘lmadi',
        );
      }
    } catch (e) {
      debugPrint('❌ completeRegistration exception: $e');
      if (e is DioException) {
        debugPrint('❌ Registration API response: ${e.response?.data}');
        final responseData = e.response?.data;
        final serverMessage =
            responseData is Map
                ? responseData['message']?.toString().toLowerCase()
                : null;
        if (serverMessage == 'authentication required') {
          await funcController.deleteToken();
          return accessToken.isEmpty
              ? 'Kirish sessiyasi topilmadi. Telefon raqami va SMS kodi bilan qayta kiring.'
              : 'Lokal sinov sessiyasi yaroqsiz. Telefon raqami va SMS-kod bilan qayta kiring.';
        }
        return _apiErrorMessage(
          e.response?.data,
          e.response?.statusCode,
          e.message ?? 'Serverga ulanishda xatolik',
        );
      }
      return 'Profilni saqlashda xatolik yuz berdi.';
    }
  }

  String _apiErrorMessage(dynamic data, int? statusCode, String fallback) {
    if (data is Map) {
      final message = data['message'] ?? data['error'];
      if (message is String && message.trim().isNotEmpty) return message;
      if (message is List && message.isNotEmpty) {
        return message.map((item) => item.toString()).join('\n');
      }
    }
    return statusCode == null ? fallback : '$fallback (HTTP $statusCode)';
  }

  String _resumeErrorMessage(dynamic data, int? statusCode, String fallback) {
    if (statusCode == 401) {
      return 'Kirish muddati tugagan. Ilovaga qayta kiring.';
    }
    if (statusCode == 403) {
      return 'Rezyumeni saqlash uchun ruxsat berilmadi.';
    }
    return _apiErrorMessage(data, statusCode, fallback);
  }

  // Profilni yangilash
  Future<String?> updateProfile({
    required String firstName,
    required String lastName,
    required int districtId,
    required String birthDate,
    required String gender,
    XFile? image,
  }) async {
    try {
      final accessToken = funcController.getToken()?.trim() ?? '';
      final userId = funcController.userMe.value.data?.id;
      if (accessToken.isEmpty || userId == null || userId <= 0) {
        return 'Kirish sessiyasi topilmadi. Qayta kirib, profilni saqlang.';
      }
      String? imageUrl;
      if (image != null) {
        imageUrl = await uploadImage(image, accessToken);
        if (imageUrl == null) {
          debugPrint('❌ Rasm yuklashda muammo bo‘ldi');
          return 'Rasmni serverga yuklab bo‘lmadi.';
        }
      }

      final Map<String, dynamic> data = {
        'first_name': firstName,
        'last_name': lastName,
        'birth_date': birthDate,
        'gender': gender,
        'district_id': districtId,
      };
      if (imageUrl != null) {
        data['profile_picture'] = imageUrl;
      }
      final response = await _dio.patch(
        '$_baseUrl/user/$userId',
        data: json.encode(data),
        options: Options(
          headers: {
            'accept': 'application/json',
            'Authorization': 'Bearer $accessToken',
            'Content-Type': 'application/json',
          },
        ),
      );
      if (response.statusCode == 200) {
        debugPrint('✅ Profil yangilandi.');
        await getMe();
        return null;
      } else {
        debugPrint('❌ updateProfile xatolik: ${response.statusCode}');
        return _apiErrorMessage(
          response.data,
          response.statusCode,
          'Profilni yangilab bo‘lmadi',
        );
      }
    } catch (e) {
      debugPrint('❌ updateProfile exception: $e');
      if (e is DioException) {
        debugPrint('❌ Profile update API response: ${e.response?.data}');
        final serverMessage =
            e.response?.data is Map
                ? (e.response?.data as Map)['message']?.toString().toLowerCase()
                : null;
        if (e.response?.statusCode == 401 ||
            serverMessage == 'authentication required') {
          await funcController.deleteToken();
          return 'Kirish sessiyasi lokal serverda tasdiqlanmadi. Qayta kirib, profilni saqlang.';
        }
        return _apiErrorMessage(
          e.response?.data,
          e.response?.statusCode,
          e.message ?? 'Serverga ulanishda xatolik',
        );
      }
      return 'Profilni yangilashda xatolik yuz berdi.';
    }
  }

  Future<void> updateProfileVisibility(bool visible) async {
    final userId = funcController.userMe.value.data?.id;
    final token = funcController.getToken();
    if (userId == null || token == null || token.isEmpty) {
      throw StateError('Akkauntga qayta kiring.');
    }
    await _dio.patch(
      '$_baseUrl/user/$userId',
      data: {'show_extended_profile': visible},
      options: Options(headers: {'Authorization': 'Bearer $token'}),
    );
    await getMe();
  }

  Future<Map<String, dynamic>> fetchPublicProfile(int userId) async {
    final token = funcController.getToken();
    final response = await _dio.get(
      '$_baseUrl/user/$userId',
      options: Options(headers: {'Authorization': 'Bearer $token'}),
    );
    return Map<String, dynamic>.from(response.data['data'] as Map);
  }

  Future<String?> updateContactEmail(String? email) async {
    try {
      final userId = funcController.userMe.value.data?.id;
      final token = funcController.getToken()?.trim() ?? '';
      if (userId == null || token.isEmpty) return 'Kirish sessiyasi topilmadi.';
      final response = await _dio.patch(
        '$_baseUrl/user/$userId',
        data: {'contact_email': email},
        options: Options(
          headers: {
            'accept': 'application/json',
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
        ),
      );
      if (response.statusCode == 200) {
        await getMe();
        return null;
      }
      return _apiErrorMessage(
        response.data,
        response.statusCode,
        'Email saqlanmadi',
      );
    } catch (e) {
      return e is DioException
          ? _apiErrorMessage(
            e.response?.data,
            e.response?.statusCode,
            'Email saqlanmadi',
          )
          : 'Email saqlanmadi: $e';
    }
  }

  // Kategoriyalarni olish
  Future<List<Map<String, dynamic>>> fetchCategories({
    String? categoryType,
  }) async {
    if (categoryType == 'SERVICE' && !serviceApiEnabled) return [];
    try {
      final response = await _dio.get(
        '${categoryType == 'SERVICE' ? _serviceBaseUrl : _baseUrl}/category?page=1&limit=1000${categoryType == null ? '' : '&category_type=$categoryType'}',
        options: Options(
          headers: {
            'accept': '*/*',
            'Authorization': 'Bearer ${funcController.globalToken.value}',
          },
        ),
      );
      if (response.statusCode == 200) {
        final data = response.data['data'] as List<dynamic>;
        return data.cast<Map<String, dynamic>>();
      } else {
        throw Exception(
          'Kategoriyalarni olishda xatolik: ${response.statusCode}',
        );
      }
    } catch (e) {
      debugPrint('fetchCategories xatolik: $e');
      return [];
    }
  }

  // Posts
  Map<String, dynamic> _postQueryParameters({
    required int page,
    required int limit,
    String? search,
    String? postType,
  }) {
    final selectedDistrictId = funcController.selectedDistrict.value;
    final profileDistrictId =
        search?.trim().isNotEmpty != true &&
                funcController.getToken()?.isNotEmpty == true
            ? funcController.userMe.value.data?.district?.id
            : null;
    final chosenRegion = funcController.selectedRegion.value;
    final districtId =
        chosenRegion == null
            ? (selectedDistrictId ?? profileDistrictId)
            : selectedDistrictId;
    final query = <String, dynamic>{'page': page, 'limit': limit};
    if (postType != null) query['post_type'] = postType;
    if (districtId != null) {
      query['district_id'] = districtId;
    } else if (chosenRegion != null && chosenRegion > 0) {
      query['region_id'] = chosenRegion;
    }
    if (postType == 'SERVICE') {
      query['service_availability'] = 'AVAILABLE';
      if (funcController.serviceExperienceMin.value > 0) {
        query['service_experience_min'] =
            funcController.serviceExperienceMin.value;
      }
      query['service_sort'] = funcController.serviceSort.value;
    }
    final categoryId = funcController.selectedCategory.value;
    if (categoryId != null) query['category_id'] = categoryId;
    if (funcController.jobType.value != null) {
      query['job_type'] = funcController.jobType.value;
    }
    if (funcController.employmentType.value != null) {
      query['employment_type'] = funcController.employmentType.value;
    }
    if (funcController.minPrice.value != null) {
      query['salary_from'] = funcController.minPrice.value;
    }
    if (funcController.maxPrice.value != null) {
      query['salary_to'] = funcController.maxPrice.value;
    }
    if (search?.trim().isNotEmpty == true) query['search'] = search!.trim();
    return query;
  }

  Future<({List<Data> items, int total, bool more})> _areaPage(
    List<Map<String, dynamic>> queries,
    String? type,
  ) async {
    final pages = await Future.wait(
      queries.map((query) async {
        final response = await _dio.get(
          '${type == 'SERVICE' ? _serviceBaseUrl : _baseUrl}/posts',
          queryParameters: query,
          options: Options(
            headers: {
              'accept': '*/*',
              'Authorization': 'Bearer ${funcController.globalToken.value}',
            },
          ),
        );
        final items =
            (response.data['data'] as List)
                .map(
                  (item) =>
                      Data.fromJson(Map<String, dynamic>.from(item as Map)),
                )
                .toList();
        final total = int.tryParse('${response.data['meta']?['total']}');
        return (
          items: items,
          total: total ?? items.length,
          more:
              total == null
                  ? items.length == query['limit']
                  : query['page'] * query['limit'] < total,
        );
      }),
    );
    final items = pages.expand((p) => p.items).toList();
    if (pages.length > 1 &&
        queries.first['service_sort'] != 'rating' &&
        queries.first['service_sort'] != 'completed') {
      items.sort((a, b) => (b.createdAt ?? '').compareTo(a.createdAt ?? ''));
    }
    return (
      items: items,
      total: pages.fold<int>(0, (n, p) => n + p.total),
      more: pages.any((p) => p.more),
    );
  }

  List<Map<String, dynamic>> _areas(Map<String, dynamic> params) => areaQueries(
    params,
    funcController.extraAreas,
    funcController.selectedRegion.value,
    funcController.selectedDistrict.value,
  );

  /// Xarita lentadagi ayni filtrlar bilan e'lonlarni alohida yuklaydi.
  /// Lentani va uning sahifalash holatini o'zgartirmaydi.
  Future<List<Data>> fetchMapPosts({
    String? search,
    String? postType,
    bool changeType = false,
    String? jobType,
  }) async {
    if (postType == 'SERVICE' && !serviceApiEnabled) return [];
    const pageSize = 100;
    const maxPages = 5;
    final posts = <Data>[];
    for (var page = 1; page <= maxPages; page++) {
      final result = await _areaPage(
        _areas(
          _postQueryParameters(
              page: page,
              limit: pageSize,
              search: search,
              postType: postType,
            )
            ..removeWhere(
              (key, _) =>
                  changeType &&
                  {'job_type', 'employment_type', 'category_id'}.contains(key),
            )
            ..addAll({if (jobType != null) 'job_type': jobType}),
        ),
        postType,
      );
      posts.addAll(result.items);
      if (!result.more) break;
    }
    return posts;
  }

  Future<void> fetchPosts({
    int page = 1,
    int limit = 10,
    String? search,
    String? postType,
  }) async {
    // Qidiruv tez o‘zgarganda eski tarmoq javobi yangi natijani bosib
    // ketmasligi kerak. Keyingi sahifa ham aynan shu so‘rovga tegishli.
    final requestRevision =
        page == 1 ? ++_postRequestRevision : _postRequestRevision;
    try {
      funcController.isLoading.value = true;
      if (page == 1) funcController.postsLoadFailed.value = false;
      if (postType == 'SERVICE' && !serviceApiEnabled) {
        if (page == 1) {
          funcController.posts.clear();
          funcController.totalPosts.value = 0;
          funcController.hasMore.value = false;
        }
        return;
      }
      if (page == 1) {
        funcController.hasMore.value = true;
      }
      final queryParameters = _postQueryParameters(
        page: page,
        limit: limit,
        search: search,
        postType: postType,
      );
      final result = await _areaPage(_areas(queryParameters), postType);
      if (requestRevision != _postRequestRevision) return;
      funcController.totalPosts.value = result.total;
      funcController.hasMore.value = result.more;
      if (page == 1) funcController.posts.clear();
      final seen = funcController.posts.map((p) => p.id).toSet();
      funcController.posts.addAll(
        result.items.where((p) => p.id == null || seen.add(p.id)),
      );
    } catch (e) {
      if (requestRevision == _postRequestRevision) {
        debugPrint('fetchPosts xatolik (page $page): $e');
        if (page == 1) funcController.postsLoadFailed.value = true;
      }
    } finally {
      if (requestRevision == _postRequestRevision) {
        funcController.isLoading.value = false;
      }
    }
  }

  Future<void> fetchPostById(int postId) async {
    try {
      await _dio.get(
        '$_baseUrl/posts/$postId',
        options: Options(
          headers: {
            'accept': '*/*',
            'Authorization': 'Bearer ${funcController.globalToken.value}',
          },
        ),
      );
    } catch (e) {
      return;
    }
  }

  Future<Data?> fetchPostDetail(int postId) async {
    final response = await _dio.get('$_baseUrl/posts/$postId');
    final data = response.data is Map ? response.data['data'] : null;
    if (data is! Map) return null;
    return Data.fromJson(Map<String, dynamic>.from(data));
  }

  Future<void> fetchUserStats() async {
    final session = funcController.globalToken.value;
    try {
      funcController.isLoading.value = true;
      final response = await _dio.get(
        '$_baseUrl/posts/my-stats',
        options: Options(
          headers: {
            'accept': 'application/json',
            'Authorization': 'Bearer ${funcController.globalToken.value}',
          },
        ),
      );
      if (response.statusCode == 200 && response.data['data'] != null) {
        final data = response.data;
        //debugPrint('User stats: $data');
        if (session != funcController.globalToken.value) return;
        funcController.meStats.value = MeStats.fromJson(data);
      } else {
        ShowToast.show(
          'Xatolik',
          'Foydalanuvchining statistikasi olishda xatolik yuz berdi',
          3,
          1,
        );
        debugPrint('❌ fetchUserStats xatolik: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('fetchUserStats xatolik: $e');
    } finally {
      funcController.isLoading.value = false;
    }
  }

  /// Complete snapshot for account counters, independent of feed pagination.
  Future<List<MeData>> accountPosts() async {
    final token = funcController.globalToken.value;
    final items = <int, MeData>{};
    var page = 1;
    while (true) {
      if (token.isEmpty || token != funcController.globalToken.value) {
        throw StateError('Session changed');
      }
      final response = await _dio.get(
        '$_baseUrl/posts/mine',
        queryParameters: {'page': page, 'limit': 30},
        options: Options(headers: _serviceAuthHeaders),
      );
      if (token != funcController.globalToken.value) {
        throw StateError('Session changed');
      }
      final data = response.data['data'] as List;
      final meta = MeMeta.fromJson(response.data['meta']);
      for (final json in data) {
        final item = MeData.fromJson(json);
        items[item.id!] = item;
      }
      if (data.isEmpty || page >= (meta.totalPages ?? 1)) break;
      page++;
    }
    return items.values.toList();
  }

  Future<void> fetchMyPosts({
    int page = 1,
    int limit = 10,
    String? search,
  }) async {
    try {
      funcController.isLoading.value = true;
      if (page == 1) {
        funcController.hasMore.value = true;
      }
      String url = '$_baseUrl/posts/mine?page=$page&limit=$limit';
      if (search != null && search.isNotEmpty) {
        url += '&search=${Uri.encodeQueryComponent(search)}';
      }
      final response = await _dio.get(
        url,
        options: Options(
          headers: {
            'accept': '*/*',
            'Authorization': 'Bearer ${funcController.globalToken.value}',
          },
        ),
      );
      //debugPrint('API javobi posts (page $page): ${response.data}');
      //debugPrint('Status code: ${response.statusCode}');
      if (response.statusCode == 200) {
        final List<dynamic> data = response.data['data'];
        final meta = MeMeta.fromJson(response.data['meta']);
        funcController.totalMePosts.value = meta.total ?? 0;
        if (data.isEmpty) {
          debugPrint('Ma’lumotlar tugadi');
          funcController.hasMore.value = false;
          return;
        }
        final newPosts = data.map((json) => MeData.fromJson(json)).toList();
        if (page == 1) {
          funcController.mePosts.value = newPosts;
        } else {
          funcController.mePosts.addAll(newPosts);
        }
      } else {
        throw Exception('Postlarni olishda xatolik: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('fetchMyPosts xatolik (page $page): $e');
      rethrow;
    } finally {
      funcController.isLoading.value = false;
    }
  }

  static const maxActiveJobs = 3;
  static int activeJobCount(Iterable<MeData> items) =>
      items
          .where(
            (post) =>
                post.postType != 'SERVICE' &&
                post.status == 'APPROVED' &&
                post.isOpen == true,
          )
          .length;

  Future<bool> updateMyPost(int postId, Map<String, dynamic> changes) async {
    try {
      if (changes['is_open'] == true &&
          activeJobCount(await accountPosts()) >= maxActiveJobs) {
        return false;
      }
      final response = await _dio.patch(
        '$_baseUrl/posts/$postId',
        data: changes,
        options: Options(headers: _serviceAuthHeaders),
      );
      if (response.statusCode == 200) {
        final post = funcController.mePosts.firstWhereOrNull(
          (item) => item.id == postId,
        );
        if (post != null) {
          if (changes['title'] is String)
            post.title = changes['title'] as String;
          if (changes['content'] is String)
            post.content = changes['content'] as String;
          if (changes['is_open'] is bool)
            post.isOpen = changes['is_open'] as bool;
          if (post.postType != 'SERVICE' &&
              (changes.containsKey('title') ||
                  changes.containsKey('content'))) {
            post.status = 'PENDING';
          }
          funcController.mePosts.refresh();
        }
        return true;
      }
    } catch (e) {
      debugPrint('E’lon yangilanmadi: $e');
    }
    return false;
  }

  Future<bool> deleteMyPost(int postId) async {
    try {
      final response = await _dio.delete(
        '$_baseUrl/posts/$postId',
        options: Options(headers: _serviceAuthHeaders),
      );
      if (response.statusCode == 200 || response.statusCode == 204) {
        funcController.mePosts.removeWhere((item) => item.id == postId);
        funcController
            .totalMePosts
            .value = (funcController.totalMePosts.value - 1).clamp(0, 1 << 31);
        funcController.posts.removeWhere((item) => item.id == postId);
        return true;
      }
    } catch (e) {
      debugPrint('E’lon o‘chirilmadi: $e');
    }
    return false;
  }

  Future<void> recordPhoneInterest(int postId) async {
    try {
      await _dio.post(
        '$_baseUrl/posts/$postId/phone-interest',
        options: Options(headers: _serviceAuthHeaders),
      );
    } catch (e) {
      debugPrint('Telefon ochilishi sanalmadi: $e');
    }
  }

  Future<List<Map<String, dynamic>>> fetchSavedSearches() async {
    final response = await _dio.get(
      '$_baseUrl/posts/saved-searches',
      options: Options(headers: _serviceAuthHeaders),
    );
    final data = response.data is Map ? response.data['data'] : null;
    if (data is! List) return [];
    return data
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Future<void> saveSearch({
    required String query,
    String? postType,
    int? regionId,
    int? districtId,
    bool notify = true,
  }) async {
    await _dio.post(
      '$_baseUrl/posts/saved-searches',
      data: {
        'query': query.trim(),
        if (postType != null) 'post_type': postType,
        if (regionId != null && regionId > 0) 'region_id': regionId,
        if (districtId != null && districtId > 0) 'district_id': districtId,
        'notify': notify,
      },
      options: Options(headers: _serviceAuthHeaders),
    );
  }

  Future<void> deleteSavedSearch(int id) async {
    await _dio.delete(
      '$_baseUrl/posts/saved-searches/$id',
      options: Options(headers: _serviceAuthHeaders),
    );
  }

  Future<bool> createPost(
    Map<String, dynamic> postData,
    String token, {
    bool useServiceApi = false,
  }) async {
    lastPostError = null;
    try {
      if (!useServiceApi &&
          postData['post_type'] != 'SERVICE' &&
          activeJobCount(await accountPosts()) >= maxActiveJobs) {
        lastPostError = 'Bir vaqtda 3 ta faol ish e’loni bo‘lishi mumkin.';
        ShowToast.show('E’lonlar limiti', lastPostError!, 3, 1);
        return false;
      }
      final response = await _dio.post(
        '${useServiceApi ? _serviceBaseUrl : _baseUrl}/posts',
        data: json.encode(postData),
        options: Options(
          receiveTimeout: const Duration(seconds: 30),
          headers: {
            'accept': '*/*',
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
        ),
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        debugPrint('✅ Post muvaffaqiyatli yaratildi.');
        return true;
      } else {
        debugPrint('❌ createPost xatolik: ${response.statusCode}');
        lastPostError =
            'Server e’lonni qabul qilmadi (${response.statusCode}).';
        ShowToast.show(
          'Xatolik'.tr,
          'Post yuborishda xatolik yuz berdi'.tr,
          3,
          1,
        );
        return false;
      }
    } on DioException catch (e) {
      final message =
          e.response?.statusCode == 401
              ? 'Kirish muddati tugagan. Ilovaga qayta kiring.'
              : _apiErrorMessage(
                e.response?.data,
                e.response?.statusCode,
                'E’lon yuborilmadi. Internetni tekshirib, qayta urinib ko‘ring.',
              );
      lastPostError = message;
      debugPrint('❌ createPost exception: $e');
      ShowToast.show('E’lon yuborilmadi', message, 3, 1, duration: 6);
      return false;
    } catch (e) {
      debugPrint('❌ createPost exception: $e');
      lastPostError = 'E’lon yuborilmadi. Qayta urinib ko‘ring.';
      ShowToast.show('E’lon yuborilmadi', 'Qayta urinib ko‘ring.', 3, 1);
      return false;
    }
  }

  Future<void> updateServiceListing(int id, Map<String, dynamic> data) async {
    if (!serviceApiEnabled) throw StateError('Xizmatlar hozir mavjud emas.');
    await _dio.patch(
      '$_serviceBaseUrl/posts/$id',
      data: data,
      options: Options(headers: _serviceAuthHeaders),
    );
  }

  Future<void> deleteServiceListing(int id) async {
    if (!serviceApiEnabled) throw StateError('Xizmatlar hozir mavjud emas.');
    await _dio.delete(
      '$_serviceBaseUrl/posts/$id',
      options: Options(headers: _serviceAuthHeaders),
    );
  }

  dynamic _servicePayload(dynamic responseData) {
    if (responseData is Map && responseData.containsKey('data')) {
      return responseData['data'];
    }
    return responseData;
  }

  Future<Map<String, dynamic>?> fetchServiceProviderProfile() async {
    if (!serviceApiEnabled) return null;
    final response = await _dio.get(
      '$_serviceBaseUrl/services/profile/me',
      options: Options(headers: _serviceAuthHeaders),
    );
    final payload = _servicePayload(response.data);
    if (payload is Map) return Map<String, dynamic>.from(payload);
    return null;
  }

  Future<List<Map<String, dynamic>>> fetchMyServiceListings() async {
    if (!serviceApiEnabled) return const [];
    final response = await _dio.get(
      '$_serviceBaseUrl/services/listings/me',
      options: Options(headers: _serviceAuthHeaders),
    );
    final data = _servicePayload(response.data);
    if (data is List) {
      return data
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    }
    return const [];
  }

  Future<Map<String, dynamic>> saveServiceProviderProfile(
    Map<String, dynamic> values,
  ) async {
    if (!serviceApiEnabled)
      throw StateError(
        'Xizmatlar API lokal serverga ulanmaguncha yopiq turadi.',
      );
    final response = await _dio.patch(
      '$_serviceBaseUrl/services/profile/me',
      data: values,
      options: Options(headers: _serviceAuthHeaders),
    );
    final payload = _servicePayload(response.data);
    if (payload is! Map)
      throw const FormatException('Profil javobi noto‘g‘ri.');
    return Map<String, dynamic>.from(payload);
  }

  Future<Map<String, dynamic>> setServiceProviderAvailability(
    String availability,
  ) async {
    if (!serviceApiEnabled)
      throw StateError(
        'Xizmatlar API lokal serverga ulanmaguncha yopiq turadi.',
      );
    final response = await _dio.patch(
      '$_serviceBaseUrl/services/profile/me/availability',
      data: {'availability': availability},
      options: Options(headers: _serviceAuthHeaders),
    );
    final payload = _servicePayload(response.data);
    if (payload is! Map) throw const FormatException('Holat javobi noto‘g‘ri.');
    return Map<String, dynamic>.from(payload);
  }

  Future<Map<String, dynamic>> setServiceListingAvailability(
    int listingId,
    String availability,
  ) async {
    if (!serviceApiEnabled)
      throw StateError(
        'Xizmatlar API lokal serverga ulanmaguncha yopiq turadi.',
      );
    final response = await _dio.patch(
      '$_serviceBaseUrl/services/listings/$listingId/availability',
      data: {'availability': availability},
      options: Options(headers: _serviceAuthHeaders),
    );
    final payload = _servicePayload(response.data);
    if (payload is! Map)
      throw const FormatException('Xizmat holati javobi noto‘g‘ri.');
    return Map<String, dynamic>.from(payload);
  }

  Future<List<Map<String, dynamic>>> fetchMyServiceOrders() async {
    if (!serviceApiEnabled) return const [];
    final response = await _dio.get(
      '$_serviceBaseUrl/services/orders/me',
      options: Options(headers: _serviceAuthHeaders),
    );
    final payload = _servicePayload(response.data);
    if (payload is List)
      return payload
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
    return const [];
  }

  Future<void> updateServiceOrder(
    int orderId,
    String status, {
    String? note,
  }) async {
    if (!serviceApiEnabled)
      throw StateError(
        'Xizmatlar API lokal serverga ulanmaguncha yopiq turadi.',
      );
    await _dio.patch(
      '$_serviceBaseUrl/services/orders/$orderId/status',
      data: {'status': status, if (note != null) 'note': note},
      options: Options(headers: _serviceAuthHeaders),
    );
  }

  Future<int?> createServiceOrder(
    int servicePostId,
    String description, {
    String? address,
    String? requestedFor,
  }) async {
    if (!serviceApiEnabled)
      throw StateError(
        'Xizmatlar API lokal serverga ulanmaguncha yopiq turadi.',
      );
    final response = await _dio.post(
      '$_serviceBaseUrl/services/orders',
      data: {
        'service_post_id': servicePostId,
        'description': description,
        if (address?.trim().isNotEmpty == true) 'address': address!.trim(),
        if (requestedFor?.trim().isNotEmpty == true)
          'requested_for': requestedFor!.trim(),
      },
      options: Options(
        headers: {
          'Authorization': 'Bearer ${funcController.globalToken.value}',
        },
      ),
    );
    final payload = _servicePayload(response.data);
    if (payload is Map) {
      return int.tryParse('${payload['chat_room_id'] ?? ''}');
    }
    return null;
  }

  Future<Map<String, dynamic>> fetchServiceProviderSummary(
    int profileId,
  ) async {
    if (!serviceApiEnabled)
      throw StateError(
        'Xizmatlar API lokal serverga ulanmaguncha yopiq turadi.',
      );
    final response = await _dio.get(
      '$_serviceBaseUrl/services/providers/$profileId',
    );
    final payload = _servicePayload(response.data);
    if (payload is! Map)
      throw const FormatException('Mutaxassis ma’lumoti noto‘g‘ri.');
    return Map<String, dynamic>.from(payload);
  }

  Future<void> submitServiceReview(
    int orderId,
    int rating,
    String comment,
  ) async {
    if (!serviceApiEnabled)
      throw StateError(
        'Xizmatlar API lokal serverga ulanmaguncha yopiq turadi.',
      );
    await _dio.post(
      '$_serviceBaseUrl/services/orders/$orderId/review',
      data: {
        'rating': rating,
        if (comment.trim().isNotEmpty) 'comment': comment.trim(),
      },
      options: Options(
        headers: {
          'Authorization': 'Bearer ${funcController.globalToken.value}',
        },
      ),
    );
  }

  Future<void> submitCustomerReview(
    int orderId,
    int rating,
    String comment,
  ) async {
    await _dio.post(
      '$_serviceBaseUrl/services/orders/$orderId/review-customer',
      data: {
        'rating': rating,
        if (comment.trim().isNotEmpty) 'comment': comment.trim(),
      },
      options: Options(headers: _serviceAuthHeaders),
    );
  }

  final wishlistLoading = false.obs;
  final wishlistFailed = false.obs;
  int _wishlistRequest = 0;

  Future<void> fetchWishlist() async {
    final token = funcController.globalToken.value;
    if (token.isEmpty) return;
    final request = ++_wishlistRequest;
    bool current() =>
        request == _wishlistRequest &&
        token == funcController.globalToken.value;
    wishlistLoading.value = true;
    wishlistFailed.value = false;
    try {
      final response = await _dio.get(
        '$_baseUrl/wishlist',
        options: Options(
          headers: _serviceAuthHeaders,
          validateStatus: (status) => status == 200 || status == 404,
        ),
      );
      if (!current()) return;
      final body = response.data;
      if (response.statusCode == 404) {
        if (body is Map && body['message'] == 'No posts found in wishlist') {
          funcController.clearWishList();
        } else {
          wishlistFailed.value = true;
        }
        return;
      }
      final items =
          (body['data'] as List)
              .whereType<Map<String, dynamic>>()
              .map(WishList.fromJson)
              .toList();
      funcController.wishList.assignAll(items);
    } catch (_) {
      if (current()) wishlistFailed.value = true;
    } finally {
      if (request == _wishlistRequest) wishlistLoading.value = false;
    }
  }

  Future<ChatRooms> fetchChatRooms({
    int page = 1,
    int limit = 100,
    int? postId,
  }) async {
    try {
      final response = await _dio.get(
        '$_baseUrl/chat-rooms?page=$page&limit=$limit${postId == null ? '' : '&post_id=$postId'}',
        options: Options(
          headers: {
            'accept': 'application/json',
            'Authorization': 'Bearer ${funcController.globalToken.value}',
          },
        ),
      );
      if (response.statusCode == 200) {
        return ChatRooms.fromJson(response.data);
      } else {
        ShowToast.show('Xatolik', 'Chat rooms olishda xatolik yuz berdi', 3, 1);
        throw Exception('Chat rooms olishda xatolik: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('fetchChatRooms xatolik: $e');
      ShowToast.show('Xatolik', 'Chat rooms olishda xato yuz berdi', 3, 1);
      rethrow;
    }
  }

  Future<OtherRoom?> findChatForPost(int postId) async {
    final rooms = (await fetchChatRooms(postId: postId)).data;
    for (final room in rooms.applicationRooms) {
      if (room.application.post.id == postId) {
        return OtherRoom(
          id: room.id,
          user1: room.user1,
          user2: room.user2,
          application: room.application,
          createdAt: room.createdAt,
          updatedAt: room.updatedAt,
          isApplicantRejected: room.isApplicantRejected,
        );
      }
    }
    return null;
  }

  Future<OtherRoom> fetchChatRoom(int roomId) async {
    final response = await _dio.get(
      '$_baseUrl/chat-rooms/$roomId',
      options: Options(
        headers: {
          'accept': 'application/json',
          'Authorization': 'Bearer ${funcController.globalToken.value}',
        },
      ),
    );
    return OtherRoom.fromJson(response.data['data']);
  }

  // Chat room xabarlarini olish
  Future<ChatRoomMessagesResponse> fetchChatRoomMessages(
    int chatRoomId, {
    int page = 1,
    int limit = 20,
  }) async {
    try {
      final response = await _dio.get(
        '$_baseUrl/message/chat-room/$chatRoomId?page=$page&limit=$limit',
        options: Options(
          headers: {
            'accept': '*/*',
            'Authorization': 'Bearer ${funcController.globalToken.value}',
          },
        ),
      );
      print(response.statusCode.toString());
      //log(response.data.toString());
      if (response.statusCode == 200) {
        return ChatRoomMessagesResponse.fromJson(response.data);
      } else {
        ShowToast.show(
          'Xatolik',
          'Chat room xabarlarini olishda xatolik yuz berdi',
          3,
          1,
        );
        throw Exception(
          'Chat room xabarlarini olishda xatolik: ${response.statusCode}',
        );
      }
    } catch (e) {
      debugPrint('fetchChatRoomMessages xatolik: $e');
      ShowToast.show(
        'Xatolik',
        'Chat room xabarlarini olishda xato yuz berdi',
        3,
        1,
      );
      rethrow;
    }
  }

  // Xabar yuborish
  Future<ChatRoomMessage?> sendMessage({
    required String content,
    required int chatRoomId,
    int? resumeId,
    String? mediaUrl,
  }) async {
    try {
      final data = {
        'content': content,
        'chat_room_id': chatRoomId,
        'resume_id': resumeId,
        'media_url': mediaUrl,
      };

      final response = await _dio.post(
        '$_baseUrl/message',
        data: json.encode(data),
        options: Options(
          headers: {
            'accept': '*/*',
            'Authorization': 'Bearer ${funcController.globalToken.value}',
            'Content-Type': 'application/json',
          },
        ),
      );

      if (response.statusCode == 200 || response.statusCode == 201) {
        return ChatRoomMessage.fromJson(response.data['data']);
      } else {
        ShowToast.show('Xatolik', 'Xabar yuborishda xatolik yuz berdi', 3, 1);
        debugPrint('sendMessage xatolik: ${response.statusCode}');
        return null;
      }
    } catch (e) {
      debugPrint('sendMessage exception: $e');
      ShowToast.show('Xatolik', 'Xabar yuborishda xato yuz berdi', 3, 1);
      return null;
    }
  }

  // Xabarni yangilash
  Future<Map<String, dynamic>> updateMessage(
    int messageId,
    String newContent,
  ) async {
    try {
      final response = await _dio.patch(
        '$_baseUrl/message/$messageId',
        data: json.encode({'content': newContent}),
        options: Options(
          headers: {
            'accept': '*/*',
            'Authorization': 'Bearer ${funcController.globalToken.value}',
            'Content-Type': 'application/json',
          },
        ),
      );

      if (response.statusCode == 200) {
        return {'success': true, 'data': response.data};
      } else {
        ShowToast.show(
          'Xatolik',
          'Xabarni yangilashda xatolik yuz berdi',
          3,
          1,
        );
        debugPrint('updateMessage xatolik: ${response.statusCode}');
        return {'success': false};
      }
    } catch (e) {
      debugPrint('updateMessage exception: $e');
      ShowToast.show('Xatolik', 'Xabarni yangilashda xato yuz berdi', 3, 1);
      return {'success': false};
    }
  }

  // Xabarni o'chirish
  Future<Map<String, dynamic>> deleteMessage(
    int messageId, {
    bool forEveryone = false,
  }) async {
    try {
      final response = await _dio.delete(
        '$_baseUrl/message/$messageId',
        queryParameters: {'scope': forEveryone ? 'everyone' : 'self'},
        options: Options(
          headers: {
            'accept': '*/*',
            'Authorization': 'Bearer ${funcController.globalToken.value}',
          },
        ),
      );

      if (response.statusCode == 200 || response.statusCode == 204) {
        return {'success': true};
      } else {
        ShowToast.show(
          'Xatolik',
          'Xabarni o\'chirishda xatolik yuz berdi',
          3,
          1,
        );
        debugPrint('deleteMessage xatolik: ${response.statusCode}');
        return {'success': false};
      }
    } catch (e) {
      debugPrint('deleteMessage exception: $e');
      ShowToast.show('Xatolik', 'Xabarni o\'chirishda xato yuz berdi', 3, 1);
      return {'success': false};
    }
  }

  Future<void> deleteConversation(
    int roomId, {
    bool forEveryone = false,
  }) async {
    await _dio.delete(
      '$_baseUrl/chat-rooms/$roomId',
      queryParameters: {'scope': forEveryone ? 'everyone' : 'self'},
      options: Options(headers: _serviceAuthHeaders),
    );
  }

  // Yoqtirish (wishlist'ga qo'shish)
  Future<void> addToWishlist(int postId) async {
    debugPrint(postId.toString());
    try {
      final response = await _dio.post(
        '$_baseUrl/wishlist',
        data: {'post_id': postId},
        options: Options(
          headers: {
            'accept': '*/*',
            'Authorization': 'Bearer ${funcController.globalToken.value}',
            'Content-Type': 'application/json',
          },
        ),
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        debugPrint('Post wishlistga qo‘shildi: $postId');
        fetchWishlist(); // Wishlistni yangilash
      } else {
        throw Exception(
          'Wishlistga qo‘shishda xatolik: ${response.statusCode}',
        );
      }
    } catch (e) {
      debugPrint('addToWishlist xatolik: $e');
    }
  }

  Future<bool> removeFromWishlist(int wishlistId) async {
    final token = funcController.globalToken.value;
    if (token.isEmpty) return false;
    try {
      final response = await _dio.delete(
        '$_baseUrl/wishlist/$wishlistId',
        options: Options(headers: _serviceAuthHeaders),
      );
      if (token != funcController.globalToken.value ||
          !const [200, 201, 204].contains(response.statusCode)) {
        return false;
      }
      funcController.wishList.removeWhere((item) => item.id == wishlistId);
      if (wishlistLoading.value) await fetchWishlist();
      return true;
    } catch (_) {
      return false;
    }
  }

  // Resumelarni olish ====================================================================================
  Future<List<Data>> matchingJobs({
    required String keyword,
    required bool daily,
    int? district,
  }) async {
    final result = await _areaPage([
      {
        'post_type': 'JOB',
        'limit': 100,
        'page': 1,
        if (keyword.isNotEmpty) 'search': keyword,
        if (daily) 'job_type': 'DAILY',
        if (district != null) 'district_id': district,
      },
    ], 'JOB');
    final me = funcController.userMe.value.data?.id;
    return result.items
        .where(
          (p) =>
              p.isOpen == true &&
              p.status == 'APPROVED' &&
              p.postType == 'JOB' &&
              (me == null || p.user?.id != me) &&
              (!daily || p.jobType == 'DAILY'),
        )
        .toList();
  }

  Future<dynamic> career(
    String path, {
    String method = 'GET',
    Map<String, dynamic>? data,
  }) async {
    final response = await _dio.request(
      '$_baseUrl/$path',
      data: data,
      options: Options(method: method, headers: _serviceAuthHeaders),
    );
    return response.data['data'];
  }

  Future<Resumes> searchWorkers(
    String query,
    int page, {
    bool ready = false,
  }) async {
    final viewer = funcController.userMe.value.data?.id;
    final token = funcController.getToken();
    if (token == null || token.isEmpty) throw const WorkerLoginRequired();
    if (viewer == null) throw StateError('Profil yuklanmagan');
    final response = await _dio.get(
      '$_baseUrl/career/workers',
      queryParameters: {
        'page': page,
        'ready': ready ? 1 : 0,
        if (query.trim().isNotEmpty) 'search': query.trim(),
      },
      options: Options(headers: _serviceAuthHeaders),
    );
    if (viewer != funcController.userMe.value.data?.id ||
        token != funcController.getToken()) {
      throw const WorkerLoginRequired();
    }
    return publicWorkerPage(response.data, viewer);
  }

  Future<void> fetchMeResumes({int page = 1, int limit = 10}) async {
    try {
      funcController.isLoading.value = true;
      final userId = funcController.userMe.value.data?.id;
      if (userId == null) throw StateError('Profil yuklanmagan');
      final query = <String, dynamic>{
        'page': page,
        'limit': limit,
        'user_id': userId,
      };
      final response = await _dio.get(
        '$_baseUrl/resumes',
        queryParameters: query,
        options: Options(
          headers: {
            'accept': '*/*',
            'Authorization':
                'Bearer ${funcController.getToken()?.trim() ?? ''}',
          },
        ),
      );
      //debugPrint('API javobi resumes (page $page): ${response.data}');
      //debugPrint('Status code: ${response.statusCode}');

      if (response.statusCode == 200) {
        final jsonData = response.data;
        if (funcController.userMe.value.data?.id != userId) return;
        final resumes = Resumes.fromJson(jsonData);
        funcController.resumes.value = resumes.data ?? [];
        funcController.totalResumes.value = resumes.meta?.total ?? 0;
        if (resumes.data == null || resumes.data!.isEmpty) {
          debugPrint('Ma’lumotlar tugadi');
          funcController.hasMore.value = false;
        } else {
          funcController.hasMore.value =
              (resumes.meta?.total ?? 0) > funcController.resumes.length;
        }
      } else {
        throw Exception('Resumelarni olishda xatolik: ${response.statusCode}');
      }
    } catch (e) {
      debugPrint('fetchResumes xatolik (page $page): $e');
      ShowToast.show('Xatolik', 'Resumelarni olishda xato yuz berdi', 3, 1);
    } finally {
      funcController.isLoading.value = false;
    }
  }

  // Resume yaratish
  bool _creatingResume = false;
  Future<bool> createResume({
    required String title,
    required String content,
    required List<Map<String, dynamic>> education,
    required List<Map<String, dynamic>> experience,
    bool isPublic = false,
    File? file,
  }) async {
    if (_creatingResume) return false;
    _creatingResume = true;
    try {
      funcController.isLoading.value = true;
      final token = funcController.getToken()?.trim() ?? '';
      if (token.isEmpty) {
        ShowToast.show(
          'Kirish talab qilinadi',
          'Rezyumeni saqlash uchun qayta kiring.',
          3,
          1,
        );
        return false;
      }
      final userId = funcController.userMe.value.data?.id;
      if (userId == null) {
        ShowToast.show('Rezyume', 'Profilni yangilab qayta urining.', 3, 1);
        return false;
      }
      final check = await _dio.get(
        '$_baseUrl/resumes',
        queryParameters: {'page': 1, 'limit': 1, 'user_id': userId},
        options: Options(headers: _serviceAuthHeaders),
      );
      final count = check.data['meta']['total'] as int;
      if (count >= 3 || token != funcController.globalToken.value) {
        ShowToast.show(
          'Rezyume',
          'Eng ko‘pi bilan 3 ta rezyume saqlashingiz mumkin',
          3,
          1,
        );
        return false;
      }
      String? fileUrl;
      if (file != null) {
        fileUrl = await uploadImage(file, token);
        if (fileUrl == null) {
          ShowToast.show(
            'Xatolik'.tr,
            'Fayl yuklashda xato yuz berdi'.tr,
            3,
            1,
          );
          return false;
        }
      }
      final data = {
        'title': title,
        'content': content,
        'education': education,
        'experience': experience,
        'is_public': isPublic,
        if (fileUrl != null) 'file_url': fileUrl,
      };
      final response = await _dio.post(
        '$_baseUrl/resumes',
        data: json.encode(data),
        options: Options(
          headers: {
            'accept': '*/*',
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
        ),
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        ShowToast.show(
          'Muvaffaqiyatli',
          'Resume muvaffaqiyatli yaratildi',
          3,
          1,
        );
        await fetchMeResumes(page: 1); // Ro'yxatni yangilash
        return true;
      } else {
        ShowToast.show(
          'Xatolik'.tr,
          _resumeErrorMessage(
            response.data,
            response.statusCode,
            'Rezyume saqlanmadi',
          ),
          3,
          1,
        );
        return false;
      }
    } on DioException catch (e) {
      ShowToast.show(
        'Xatolik'.tr,
        _resumeErrorMessage(
          e.response?.data,
          e.response?.statusCode,
          e.response == null
              ? 'Lokal serverga ulanib bo‘lmadi. Server ishlayotganini tekshiring.'
              : 'Rezyume saqlanmadi',
        ),
        4,
        1,
      );
      debugPrint('createResume xatolik: $e');
      return false;
    } catch (e) {
      ShowToast.show('Xatolik'.tr, 'Rezyume saqlanmadi.', 3, 1);
      debugPrint('createResume xatolik: $e');
      return false;
    } finally {
      _creatingResume = false;
      funcController.isLoading.value = false;
    }
  }

  /// Returns a message for the dialog if the resume could not be deleted.
  Future<String?> deleteResume(int resumeId) async {
    final token = funcController.getToken()?.trim() ?? '';
    if (token.isEmpty) return 'Rezyumeni o‘chirish uchun qayta kiring.'.tr;

    try {
      await _dio.delete(
        '$_baseUrl/resumes/$resumeId',
        options: Options(
          headers: {'accept': '*/*', 'Authorization': 'Bearer $token'},
        ),
      );
      funcController.resumes.removeWhere((resume) => resume.id == resumeId);
      if (funcController.totalResumes.value > 0) {
        funcController.totalResumes.value--;
      }
      return null;
    } on DioException catch (error) {
      final status = error.response?.statusCode;
      debugPrint('deleteResume failed: ${status ?? error.type}');
      return switch (status) {
        401 => 'Rezyumeni o‘chirish uchun qayta kiring.'.tr,
        403 => 'Bu rezyumeni o‘chirishga ruxsat yo‘q.'.tr,
        404 => 'Rezyume topilmadi. Ro‘yxatni yangilang.'.tr,
        null => 'Server bilan bog‘lanib bo‘lmadi. Qayta urinib ko‘ring.'.tr,
        _ => "${'Rezyumeni o‘chirib bo‘lmadi'.tr} ($status)",
      };
    }
  }

  // Resume yangilash
  Future<bool> updateResume({
    required int resumeId,
    required String title,
    required String content,
    required List<Map<String, dynamic>> education,
    required List<Map<String, dynamic>> experience,
    bool isPublic = false,
    File? file,
  }) async {
    try {
      funcController.isLoading.value = true;
      final token = funcController.getToken()?.trim() ?? '';
      if (token.isEmpty) {
        ShowToast.show(
          'Kirish talab qilinadi',
          'Rezyumeni yangilash uchun qayta kiring.',
          3,
          1,
        );
        return false;
      }
      String? fileUrl;
      if (file != null) {
        fileUrl = await uploadImage(file, token);
        if (fileUrl == null) {
          ShowToast.show('Xatolik', 'Fayl yuklashda xato yuz berdi', 3, 1);
          return false;
        }
      }

      final data = {
        'title': title,
        'content': content,
        'education': education,
        'experience': experience,
        'is_public': isPublic,
        if (fileUrl != null) 'file_url': fileUrl,
      };
      final response = await _dio.patch(
        '$_baseUrl/resumes/$resumeId',
        data: json.encode(data),
        options: Options(
          headers: {
            'accept': '*/*',
            'Authorization': 'Bearer $token',
            'Content-Type': 'application/json',
          },
        ),
      );
      if (response.statusCode == 200) {
        ShowToast.show(
          'Muvaffaqiyatli',
          isPublic
              ? 'Rezyume yangilandi va Ochiq holatga o‘tkazildi.'
              : 'Rezyume yangilandi va Yopiq holatda saqlandi.',
          3,
          1,
        );
        await fetchMeResumes(page: 1); // Ro'yxatni yangilash
        return true;
      } else {
        ShowToast.show(
          'Xatolik',
          _resumeErrorMessage(
            response.data,
            response.statusCode,
            'Rezyume yangilanmadi',
          ),
          3,
          1,
        );
        return false;
      }
    } on DioException catch (e) {
      ShowToast.show(
        'Xatolik',
        _resumeErrorMessage(
          e.response?.data,
          e.response?.statusCode,
          e.response == null
              ? 'Lokal serverga ulanib bo‘lmadi. Server ishlayotganini tekshiring.'
              : 'Rezyume yangilanmadi',
        ),
        4,
        1,
      );
      debugPrint('updateResume xatolik: $e');
      return false;
    } catch (e) {
      ShowToast.show('Xatolik', 'Rezyume yangilanmadi.', 3, 1);
      debugPrint('updateResume xatolik: $e');
      return false;
    } finally {
      funcController.isLoading.value = false;
    }
  }

  // Qurilmalarni olish ====================================================================================

  Future<bool>? _deviceRequest;
  String? _readingSession;
  Future<bool> fetchDevices() async {
    final session = funcController.getToken();
    if (session == null || session.isEmpty) return false;
    if (_readingSession == session && _deviceRequest != null)
      return _deviceRequest!;
    _readingSession = session;
    final request = _readDevices(session);
    _deviceRequest = request;
    try {
      return await request;
    } finally {
      if (identical(request, _deviceRequest)) {
        _deviceRequest = null;
        _readingSession = null;
      }
    }
  }

  Future<bool> _readDevices(String session) async {
    try {
      final response = await _dio.get(
        '$_baseUrl/devices',
        options: Options(headers: {'Authorization': 'Bearer $session'}),
      );
      if (session != funcController.globalToken.value) return false;
      final body = response.data;
      final parsed = DevicesModel.fromJson(
        body is List ? {'data': body} : body,
      );
      if (parsed.data == null) return false;
      funcController.devicesModel.value = parsed;
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<void> syncDevice(DevicesData? existing, String session) async {
    if (session.isEmpty || funcController.globalToken.value != session) return;
    final options = Options(headers: {'Authorization': 'Bearer $session'});
    final token = funcController.fcmToken.value;
    final attributes = {
      'deviceName': funcController.deviceName.value,
      'deviceModel': funcController.deviceModel.value,
      'isActive': true,
      if (token.isNotEmpty || existing == null) 'fcmToken': token,
    };
    if (existing == null) {
      await _dio.post(
        '$_baseUrl/devices',
        data: {
          ...attributes,
          'deviceId': funcController.deviceId.value,
          'platform': funcController.platform.value,
        },
        options: options,
      );
    } else {
      final id = existing.id;
      if (id == null) return;
      if (existing.isActive != true ||
          (token.isNotEmpty && existing.fcmToken != token)) {
        await _dio.patch(
          '$_baseUrl/devices/$id',
          data: attributes,
          options: options,
        );
      }
      if (funcController.globalToken.value != session) return;
      await _dio.post('$_baseUrl/devices/$id/login', options: options);
    }
    if (funcController.globalToken.value == session) {
      await _deviceRequest;
      if (funcController.globalToken.value == session) await fetchDevices();
    }
  }

  Future<void> deleteDevice(int id) async {
    try {
      final session = funcController.getToken();
      if (session == null || session.isEmpty) return;
      final response = await _dio.delete(
        '$_baseUrl/devices/$id',
        options: Options(
          headers: {
            'accept': '*/*',
            'Authorization': 'Bearer ${funcController.globalToken.value}',
          },
        ),
      );
      if (session != funcController.globalToken.value) return;
      if ((response.statusCode ?? 0) ~/ 100 == 2) {
        ShowToast.show(
          'Muvaffaqiyatli',
          'Qurilma muvaffaqiyatli o‘chirildi',
          3,
          1,
        );
        await _deviceRequest;
        if (session == funcController.globalToken.value) await fetchDevices();
      } else {
        ShowToast.show(
          'Xatolik',
          'Qurilma o‘chirishda xato: ${response.statusCode}',
          3,
          1,
        );
      }
    } catch (_) {
      ShowToast.show('Xatolik', 'Qurilmani o‘chirib bo‘lmadi', 3, 1);
    }
  }

  //murojaat qilish ===============================================================================
  Future<List<Map<String, dynamic>>> fetchMyApplications() async {
    final response = await _dio.get(
      '$_baseUrl/applications/my-applications',
      options: Options(headers: _serviceAuthHeaders),
    );
    final body = response.data;
    final entries = body is Map ? body['data'] : body;
    if (entries is! List) return [];
    return entries
        .whereType<Map>()
        .map((entry) => Map<String, dynamic>.from(entry))
        .toList();
  }

  Future<Map<String, dynamic>?> fetchMyPostReport(int postId) async {
    final response = await _dio.get(
      '$_baseUrl/report/mine/post/$postId',
      options: Options(headers: _serviceAuthHeaders),
    );
    final data = response.data is Map ? response.data['data'] : null;
    return data is Map ? Map<String, dynamic>.from(data) : null;
  }

  Future<Map<String, dynamic>> reportPost(int postId, String message) async {
    final response = await _dio.post(
      '$_baseUrl/report',
      data: {
        'target_type': 'POST',
        'target_id': postId,
        'message': message.trim(),
      },
      options: Options(headers: _serviceAuthHeaders),
    );
    final data = response.data is Map ? response.data['data'] : null;
    if (data is! Map) throw StateError('Report response missing');
    return Map<String, dynamic>.from(data);
  }

  Future<void> withdrawApplication(int id) async {
    await _dio.patch(
      '$_baseUrl/applications/$id/withdraw',
      options: Options(headers: _serviceAuthHeaders),
    );
  }

  Future<int?> createApplication(
    int postId,
    String message,
    int resumeId,
  ) async {
    try {
      final response = await _dio.post(
        '$_baseUrl/applications',
        data: {'post_id': postId, 'message': message, 'resume_id': resumeId},
        options: Options(
          headers: {
            'accept': '*/*',
            'Authorization': 'Bearer ${funcController.globalToken.value}',
          },
        ),
      );
      debugPrint(response.statusCode.toString());
      if (response.statusCode == 200 || response.statusCode == 201) {
        ShowToast.show(
          'Muvaffaqiyatli',
          'Murojaat muvaffaqiyatli yuborildi',
          2,
          1,
        );
        return (response.data['data']?['chat_room_id'] as num?)?.toInt();
      } else {
        ShowToast.show(
          'Xatolik',
          'Murojaat yuborishda xato: ${response.statusCode}',
          3,
          1,
        );
      }
    } on DioException catch (e) {
      final message =
          e.response?.data is Map
              ? e.response?.data['message']?.toString()
              : null;
      ShowToast.show('Xatolik', message ?? 'Murojaat yuborilmadi', 3, 1);
      debugPrint('createApplication xatolik: $e');
    } catch (e) {
      ShowToast.show('Xatolik', 'Murojaat yuborilmadi', 3, 1);
      debugPrint('createApplication xatolik: $e');
    }
    return null;
  }

  // Notifications
  Future<NotificationResponse?> fetchNotifications({
    int page = 1,
    int limit = 10,
  }) async {
    try {
      final session = funcController.getToken();
      if (session == null || session.isEmpty) return null;
      final response = await _dio.get(
        '$_baseUrl/user-notifications?page=$page&limit=$limit',
        options: Options(
          headers: {
            'accept': '*/*',
            'Authorization': 'Bearer ${funcController.globalToken.value}',
          },
        ),
      );
      debugPrint('Bildirishnomalar so‘rovi bajarildi: ${response.statusCode}');
      if (response.statusCode == 200) {
        if (session != funcController.globalToken.value) return null;
        return NotificationResponse.fromJson(response.data);
      } else {
        debugPrint('Notifications olishda xatolik: ${response.statusCode}');
        return null;
      }
    } catch (e) {
      debugPrint('fetchNotifications xatolik: $e');
      return null;
    }
  }

  // Mark notification as read
  Future<bool> markNotificationAsRead(int notificationId) async {
    try {
      final response = await _dio.patch(
        '$_baseUrl/user-notifications/$notificationId/read',
        options: Options(
          headers: {
            'accept': '*/*',
            'Authorization': 'Bearer ${funcController.globalToken.value}',
          },
        ),
      );
      debugPrint('Mark notification as read response: ${response.statusCode}');
      if (response.statusCode == 200 || response.statusCode == 201) {
        return true;
      } else {
        debugPrint('Mark notification as read xatolik: ${response.statusCode}');
        return false;
      }
    } catch (e) {
      debugPrint('markNotificationAsRead xatolik: $e');
      return false;
    }
  }

  // Mark all notifications as read
  Future<bool> markAllNotificationsAsRead() async {
    try {
      final response = await _dio.patch(
        '$_baseUrl/user-notifications/read-all',
        options: Options(
          headers: {
            'accept': '*/*',
            'Authorization': 'Bearer ${funcController.globalToken.value}',
          },
        ),
      );
      debugPrint(
        'Mark all notifications as read response: ${response.statusCode}',
      );
      if (response.statusCode == 200 || response.statusCode == 201) {
        return true;
      } else {
        debugPrint(
          'Mark all notifications as read xatolik: ${response.statusCode}',
        );
        return false;
      }
    } catch (e) {
      debugPrint('markAllNotificationsAsRead xatolik: $e');
      return false;
    }
  }
}
