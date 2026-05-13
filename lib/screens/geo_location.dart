class GeoLocation {
  final double latitude;
  final double longitude;

  GeoLocation({
    required this.latitude,
    required this.longitude,
  });

  /// Formats the coordinates to 4 decimal places for display purposes.
  @override
  String toString() {
    return "${latitude.toStringAsFixed(4)}, ${longitude.toStringAsFixed(4)}";
  }

  /// Converts the GeoLocation instance to a Map for potential database or JSON usage.
  Map<String, dynamic> toMap() {
    return {
      'latitude': latitude,
      'longitude': longitude,
    };
  }

  /// Creates a GeoLocation instance from a Map.
  factory GeoLocation.fromMap(Map<String, dynamic> map) {
    return GeoLocation(
      latitude: map['latitude'] as double,
      longitude: map['longitude'] as double,
    );
  }
}
