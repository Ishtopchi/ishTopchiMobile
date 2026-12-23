import 'dart:io';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:image_picker/image_picker.dart';
import 'package:get_storage/get_storage.dart';
import 'package:path_provider/path_provider.dart';
import '../../../controllers/api_controller.dart';
import '../../../core/models/resumes_model.dart';
import '../../../core/services/show_toast.dart';

class CreateResumeController extends GetxController {
  static const int maxEducationEntries = 5;
  static const int maxExperienceEntries = 5;
  final titleController = ''.obs;
  final contentController = ''.obs;
  final educationList = <Education>[].obs;
  final experienceList = <Experience>[].obs;
  final selectedFile = Rx<File?>(null);
  final isLoading = false.obs;
  final isEditing = false.obs;
  final resumeId = Rx<int?>(null);
  final isPublic = false.obs;
  bool successfullySaved = false;

  final ApiController apiController = Get.find<ApiController>();
  final GetStorage _storage = GetStorage();

  String? get _draftKey {
    var userId = apiController.funcController.userMe.value.data?.id;
    if (userId == null) {
      try {
        final token = apiController.funcController.getToken() ?? '';
        final parts = token.split('.');
        if (parts.length == 3) {
          final payload = jsonDecode(utf8.decode(base64Url.decode(base64Url.normalize(parts[1]))));
          userId = int.tryParse(payload['id']?.toString() ?? '');
        }
      } catch (_) {
        return null;
      }
    }
    return userId == null ? null : 'resume_draft_$userId';
  }

  bool get hasDraft => _draftKey != null && _storage.read(_draftKey!) is Map;

  Future<void> saveDraft() async {
    final key = _draftKey;
    if (key == null || isEditing.value || successfullySaved) return;
    if (titleController.value.trim().isEmpty && contentController.value.trim().isEmpty &&
        educationList.isEmpty && experienceList.isEmpty) return;
    String? savedFilePath;
    final file = selectedFile.value;
    if (file != null && await file.exists()) {
      final directory = await getApplicationSupportDirectory();
      final suffix = file.path.split('.').last.toLowerCase();
      final destination = '${directory.path}/$key.${suffix == 'png' ? 'png' : 'jpg'}';
      if (file.path != destination) {
        await file.copy(destination);
        selectedFile.value = File(destination);
      }
      savedFilePath = destination;
    }
    await _storage.write(key, {
      'title': titleController.value,
      'content': contentController.value,
      'public': isPublic.value,
      'file_path': savedFilePath,
      'education': educationList.map((entry) => {
        'degree': entry.degree, 'field': entry.field,
        'institution': entry.institution, 'period': entry.period,
      }).toList(),
      'experience': experienceList.map((entry) => {
        'position': entry.position, 'company': entry.company,
        'period': entry.period, 'description': entry.description,
      }).toList(),
    });
  }

  void restoreDraft() {
    final key = _draftKey;
    final value = key == null ? null : _storage.read(key);
    if (value is! Map || isEditing.value) return;
    titleController.value = value['title']?.toString() ?? '';
    contentController.value = value['content']?.toString() ?? '';
    isPublic.value = value['public'] == true;
    final filePath = value['file_path']?.toString();
    if (filePath != null && File(filePath).existsSync()) {
      selectedFile.value = File(filePath);
    }
    educationList.assignAll((value['education'] as List? ?? []).whereType<Map>().map((entry) => Education(
      degree: entry['degree']?.toString(),
      field: entry['field']?.toString(),
      institution: entry['institution']?.toString(),
      period: entry['period']?.toString(),
    )));
    experienceList.assignAll((value['experience'] as List? ?? []).whereType<Map>().map((entry) => Experience(
      position: entry['position']?.toString(),
      company: entry['company']?.toString(),
      period: entry['period']?.toString(),
      description: entry['description']?.toString(),
    )));
  }

  Future<void> clearDraft() async {
    final key = _draftKey;
    if (key == null) return;
    final draft = _storage.read(key);
    await _storage.remove(key);
    final path = draft is Map ? draft['file_path']?.toString() : null;
    if (path == null) return;
    final directory = await getApplicationSupportDirectory();
    if (!path.startsWith('${directory.path}/resume_draft_')) return;
    final file = File(path);
    if (await file.exists()) await file.delete();
  }

  // Resume ma'lumotlarini yuklash (tahrirlash uchun)
  void loadResumeData(ResumesData? resume) {
    successfullySaved = false;
    if (resume != null) {
      isEditing.value = true;
      resumeId.value = resume.id;
      titleController.value = resume.title ?? '';
      contentController.value = resume.content ?? '';
      educationList.assignAll(resume.education ?? []);
      experienceList.assignAll(resume.experience ?? []);
      isPublic.value = resume.isPublic;
      selectedFile.value =
          null; // Faylni qayta yuklash kerak bo'lsa, bu o'zgartiriladi
    } else {
      isEditing.value = false;
      resumeId.value = null;
      titleController.value = '';
      contentController.value = '';
      educationList.clear();
      experienceList.clear();
      isPublic.value = false;
      selectedFile.value = null;
    }
  }

  // Ta'lim qo'shish
  void addEducation() {
    if (educationList.length >= maxEducationEntries) {
      ShowToast.show(
        'Cheklov',
        'Eng ko‘pi bilan 5 ta ta’lim yozuvi qo‘shish mumkin',
        3,
        1,
      );
      return;
    }
    educationList.add(Education());
  }

  // Tajriba qo'shish
  void addExperience() {
    if (experienceList.length >= maxExperienceEntries) {
      ShowToast.show(
        'Cheklov',
        'Eng ko‘pi bilan 5 ta tajriba yozuvi qo‘shish mumkin',
        3,
        1,
      );
      return;
    }
    experienceList.add(Experience());
  }

  // Ta'lim o'chirish
  void removeEducation(int index) {
    educationList.removeAt(index);
  }

  // Tajriba o'chirish
  void removeExperience(int index) {
    experienceList.removeAt(index);
  }

  // Fayl tanlash
  Future<void> pickFile() async {
    final picker = ImagePicker();
    final pickedFile = await picker.pickImage(source: ImageSource.gallery);
    if (pickedFile != null) {
      selectedFile.value = File(pickedFile.path);
    }
  }

  // Validatsiya
  bool validateForm() {
    if (titleController.value.trim().isEmpty) {
      ShowToast.show('Xatolik', 'Sarlavha kiritilishi shart', 3, 1);
      return false;
    }
    if (contentController.value.trim().isEmpty) {
      ShowToast.show('Xatolik', 'Tavsif kiritilishi shart', 3, 1);
      return false;
    }
    return true;
  }

  // Resume yaratish yoki yangilash
  Future<void> saveResume() async {
    if (!validateForm()) return;

    if (!isEditing.value && apiController.funcController.resumes.length >= 3) {
      ShowToast.show(
        'Cheklov',
        'Eng ko‘pi bilan 3 ta rezyume saqlashingiz mumkin',
        3,
        1,
      );
      return;
    }

    isLoading.value = true;
    try {
      final educationData =
          educationList
              .map(
                (edu) => {
                  'degree': edu.degree,
                  'field': edu.field,
                  'institution': edu.institution,
                  'period': edu.period,
                },
              )
              .toList();

      final experienceData =
          experienceList
              .map(
                (exp) => {
                  'position': exp.position,
                  'company': exp.company,
                  'period': exp.period,
                  'description': exp.description,
                },
              )
              .toList();

      if (isEditing.value && resumeId.value != null) {
        // Resume yangilash
        final saved = await apiController.updateResume(
          resumeId: resumeId.value!,
          title: titleController.value,
          content: contentController.value,
          education: educationData,
          experience: experienceData,
          isPublic: isPublic.value,
          file: selectedFile.value,
        );
        if (!saved) return;
      } else {
        // Yangi resume yaratish
        final saved = await apiController.createResume(
          title: titleController.value,
          content: contentController.value,
          education: educationData,
          experience: experienceData,
          isPublic: isPublic.value,
          file: selectedFile.value,
        );
        if (!saved) return;
      }
      await clearDraft();
      successfullySaved = true;
      final context = Get.context;
      if (context != null && context.mounted) {
        Navigator.of(context).pop();
      }
    } catch (e) {
      ShowToast.show('Xatolik', 'Resume saqlashda xato: $e', 3, 1);
    } finally {
      isLoading.value = false;
    }
  }
}
