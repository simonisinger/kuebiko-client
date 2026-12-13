import '../json.dart';

/// A device with an API key of the current user (`/v1/devices`).
class Device {
  final int id;

  /// The User-Agent the key was created with.
  final String client;
  final DateTime? created;

  Device({required this.id, required this.client, this.created});

  factory Device.fromJson(Map json) => Device(
      id: toInt(json['id'])!,
      client: json['client'].toString(),
      created: toDateTime(json['created'])
  );
}
