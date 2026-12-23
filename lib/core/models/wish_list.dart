import 'package:ishtopchi/core/models/post_model.dart';

class WishList implements PostInterface {
  @override
  final int? id;
  @override
  final String? title;
  @override
  final String? content;
  @override
  final String? phoneNumber;
  @override
  final String? email;
  @override
  final String? pictureUrl;
  @override
  final String? salaryFrom;
  @override
  final String? salaryTo;
  @override
  final bool? isOpen;
  @override
  final String? status;
  @override
  final int? views;
  @override
  final String? jobType;
  @override
  final String? employmentType;
  @override
  final String? postType;
  @override
  final String? serviceAvailability;
  final String? serviceAvailableUntil;
  @override
  final String? servicePriceType;
  @override
  final String? serviceWorkHours;
  @override
  final String? createdAt;
  @override
  final String? updatedAt;
  @override
  final User? user;
  @override
  final Location? location;
  @override
  final Category? category;
  @override
  final District? district;
  @override
  final ServiceProvider? serviceProvider;

  WishList({
    this.id,
    this.title,
    this.content,
    this.phoneNumber,
    this.email,
    this.pictureUrl,
    this.salaryFrom,
    this.salaryTo,
    this.isOpen,
    this.status,
    this.views,
    this.jobType,
    this.employmentType,
    this.postType,
    this.serviceAvailability,
    this.serviceAvailableUntil,
    this.servicePriceType,
    this.serviceWorkHours,
    this.createdAt,
    this.updatedAt,
    this.user,
    this.location,
    this.category,
    this.district,
    this.serviceProvider,
  });

  factory WishList.fromJson(Map<String, dynamic> json) {
    return WishList(
      id: json['id'],
      title: json['title'],
      content: json['content'],
      phoneNumber: json['phone_number'],
      email: json['email'],
      pictureUrl: json['picture_url'],
      salaryFrom: json['salary_from']?.toString(),
      salaryTo: json['salary_to']?.toString(),
      isOpen: json['is_open'],
      status: json['status'],
      views: json['views'],
      jobType: json['job_type'],
      employmentType: json['employment_type'],
      postType: json['post_type'] ?? 'JOB',
      serviceAvailability: json['service_availability'],
      serviceAvailableUntil: json['service_available_until']?.toString(),
      servicePriceType: json['service_price_type'],
      serviceWorkHours: json['service_work_hours'],
      createdAt: json['created_at'],
      updatedAt: json['updated_at'],
      user: json['user'] != null ? User.fromJson(json['user']) : null,
      location:
          json['location'] != null ? Location.fromJson(json['location']) : null,
      category:
          json['category'] != null ? Category.fromJson(json['category']) : null,
      district:
          json['district'] != null ? District.fromJson(json['district']) : null,
      serviceProvider:
          json['service_provider'] != null
              ? ServiceProvider.fromJson(json['service_provider'])
              : null,
    );
  }

  @override
  Map<String, dynamic> toJson() {
    final Map<String, dynamic> data = <String, dynamic>{};
    data['id'] = id;
    data['title'] = title;
    data['content'] = content;
    data['phone_number'] = phoneNumber;
    data['email'] = email;
    data['picture_url'] = pictureUrl;
    data['salary_from'] = salaryFrom;
    data['salary_to'] = salaryTo;
    data['is_open'] = isOpen;
    data['status'] = status;
    data['views'] = views;
    data['job_type'] = jobType;
    data['employment_type'] = employmentType;
    data['post_type'] = postType;
    data['service_availability'] = serviceAvailability;
    data['service_available_until'] = serviceAvailableUntil;
    if (serviceProvider != null) {
      data['service_provider'] = serviceProvider!.toJson();
    }
    data['service_price_type'] = servicePriceType;
    data['service_work_hours'] = serviceWorkHours;
    data['created_at'] = createdAt;
    data['updated_at'] = updatedAt;
    if (user != null) {
      data['user'] = user!.toJson();
    }
    if (location != null) {
      data['location'] = location!.toJson();
    }
    if (category != null) {
      data['category'] = category!.toJson();
    }
    if (district != null) {
      data['district'] = district!.toJson();
    }
    return data;
  }
}
