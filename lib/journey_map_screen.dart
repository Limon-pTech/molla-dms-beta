import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:get/get.dart';
import '../widgets/common_app_bar.dart';
import 'dashboard_screen.dart';

class JourneyMapScreen extends StatelessWidget {
  final int businessId;
  final Map<String, dynamic> user;
  final Map<String, dynamic> business;
  final Map<String, dynamic> journey;

  const JourneyMapScreen({
    super.key,
    required this.businessId,
    required this.user,
    required this.business,
    required this.journey,
  });

  static final Map<String, String> _osmHeaders = {
    'User-Agent': 'DMS/1.0 (com.example.dms; support@dms.local)',
    'Referer': 'https://www.openstreetmap.org/',
  };

  void _goDashboard() {
    Get.offAll(
      () => DashboardScreen(user: user, business: business),
    );
  }

  @override
  Widget build(BuildContext context) {
    const backgroundColor = Color(0xFFFCF8F9);
    const primaryColor = Color(0xFF545F73);
    const titleColor = Color(0xFF323235);

    // Parse coordinates
    final startLon = double.tryParse((journey['xstr01'] ?? '0').toString()) ?? 0;
    final startLat = double.tryParse((journey['xstr02'] ?? '0').toString()) ?? 0;
    final stopLon = double.tryParse((journey['xstr03'] ?? '0').toString()) ?? 0;
    final stopLat = double.tryParse((journey['xstr04'] ?? '0').toString()) ?? 0;

    final hasStart = startLat != 0 && startLon != 0;
    final hasStop = stopLat != 0 && stopLon != 0;

    // Determine map center and zoom
    LatLng mapCenter;
    double zoom = 13.0;

    if (hasStart && hasStop) {
      // Center between start and stop
      mapCenter = LatLng(
        (startLat + stopLat) / 2,
        (startLon + stopLon) / 2,
      );

      // Calculate appropriate zoom based on distance
      final distance = _calculateApproxDistance(startLat, startLon, stopLat, stopLon);
      if (distance > 50000) {
        zoom = 10.0;
      } else if (distance > 10000) {
        zoom = 12.0;
      } else if (distance > 5000) {
        zoom = 13.0;
      } else {
        zoom = 14.0;
      }
    } else if (hasStart) {
      mapCenter = LatLng(startLat, startLon);
    } else if (hasStop) {
      mapCenter = LatLng(stopLat, stopLon);
    } else {
      mapCenter = const LatLng(23.6850, 90.3563); // Default: Bangladesh center
      zoom = 7.0;
    }

    final markers = <Marker>[];
    if (hasStart) {
      markers.add(
        Marker(
          point: LatLng(startLat, startLon),
          width: 40,
          height: 48,
          child: const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.trip_origin, color: Color(0xFF2A9D8F), size: 32),
              Text(
                'Start',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF2A9D8F),
                ),
              ),
            ],
          ),
        ),
      );
    }
    if (hasStop) {
      markers.add(
        Marker(
          point: LatLng(stopLat, stopLon),
          width: 40,
          height: 48,
          child: const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.flag, color: Colors.red, size: 32),
              Text(
                'End',
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  color: Colors.red,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final polylines = <Polyline>[];
    if (hasStart && hasStop) {
      polylines.add(
        Polyline(
          points: [
            LatLng(startLat, startLon),
            LatLng(stopLat, stopLon),
          ],
          color: const Color(0xFF545F73).withValues(alpha: 0.7),
          strokeWidth: 3.0,
        ),
      );
    }

    return Scaffold(
      backgroundColor: backgroundColor,
      appBar: CommonAppBar(
        title: 'Journey Map',
                elevation: 0,
        leadingIconColor: primaryColor,
        showHomeButton: true,
        onHomePressed: _goDashboard,
        actionsIconColor: primaryColor,
        titleStyle: const TextStyle(
          fontSize: 20,
          fontWeight: FontWeight.w800,
          color: titleColor,
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            // Legend bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
              color: Colors.white,
              child: Row(
                children: [
                  _buildLegendItem(Icons.trip_origin, const Color(0xFF2A9D8F), 'Start'),
                  const SizedBox(width: 24),
                  _buildLegendItem(Icons.flag, Colors.red, 'End'),
                  if (hasStart && hasStop) ...[
                    const SizedBox(width: 24),
                    _buildLegendItem(Icons.route_outlined, const Color(0xFF545F73), 'Path'),
                  ],
                  const Spacer(),
                  Text(
                    journey['xtrnnum']?.toString() ?? '',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF5F5F61),
                    ),
                  ),
                ],
              ),
            ),
            // Map
            Expanded(
              child: FlutterMap(
                options: MapOptions(
                  initialCenter: mapCenter,
                  initialZoom: zoom,
                ),
                children: [
                  TileLayer(
                    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png?v=2',
                    userAgentPackageName: 'com.example.dms',
                    tileProvider: NetworkTileProvider(
                      headers: Map<String, String>.from(_osmHeaders),
                    ),
                  ),
                  PolylineLayer(polylines: polylines),
                  MarkerLayer(markers: markers),
                ],
              ),
            ),
            // Bottom info
            Container(
              padding: const EdgeInsets.all(16),
              decoration: const BoxDecoration(
                color: Colors.white,
                boxShadow: [
                  BoxShadow(
                    color: Color(0x1A000000),
                    blurRadius: 8,
                    offset: Offset(0, -2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'Start: ${journey['znote']?.toString() ?? 'N/A'}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF5F5F61),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'End: ${journey['xnote']?.toString() ?? 'N/A'}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF5F5F61),
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        if (journey['xvalue01'] != null &&
                            (journey['xvalue01']?.toString() ?? '').isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            'Distance: ${journey['xvalue01']} km',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF323235),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  TextButton.icon(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close, size: 18),
                    label: const Text('Close'),
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFF545F73),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLegendItem(IconData icon, Color color, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(width: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: Color(0xFF5F5F61),
          ),
        ),
      ],
    );
  }

  double _calculateApproxDistance(double lat1, double lon1, double lat2, double lon2) {
    const double earthRadius = 6371000;
    final double dLat = _toRadians(lat2 - lat1);
    final double dLon = _toRadians(lon2 - lon1);
    final double a =
        sin(dLat / 2) * sin(dLat / 2) +
        cos(_toRadians(lat1)) *
            cos(_toRadians(lat2)) *
            sin(dLon / 2) *
            sin(dLon / 2);
    final double c = 2 * asin(sqrt(a));
    return earthRadius * c;
  }

  double _toRadians(double degree) {
    return degree * pi / 180;
  }
}