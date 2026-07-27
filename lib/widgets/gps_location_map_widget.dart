import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

class GpsLocationMapWidget extends StatelessWidget {
  final String title;
  final double? latitude;
  final double? longitude;
  final VoidCallback? onUpdatePressed;
  final bool isFetchingLocation;
  final String locationStatus;
  final String updateButtonText;
  final bool showUpdateButton;
  final double height;

  const GpsLocationMapWidget({
    super.key,
    required this.title,
    this.latitude,
    this.longitude,
    this.onUpdatePressed,
    this.isFetchingLocation = false,
    this.locationStatus = 'No location selected.',
    this.updateButtonText = 'Update Current Location',
    this.showUpdateButton = true,
    this.height = 200,
  });

  static final Map<String, String> _osmHeaders = {
    'User-Agent': 'DMS/1.0 (com.example.dms; support@dms.local)',
    'Referer': 'https://www.openstreetmap.org/',
  };

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(Icons.location_on_sharp, color: colorScheme.primary, size: 20),
            const SizedBox(width: 8),
            Text(
              title,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w600,
                color: colorScheme.onSurface,
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),
        Container(
          height: height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
              color: colorScheme.outlineVariant.withValues(alpha: 0.3),
            ),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: latitude != null && longitude != null
                ? FlutterMap(
                    options: MapOptions(
                      initialCenter: LatLng(latitude!, longitude!),
                      initialZoom: 15.0,
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png?v=2',
                        userAgentPackageName: 'com.example.dms',
                        tileProvider: NetworkTileProvider(
                          headers: Map<String, String>.from(_osmHeaders),
                        ),
                      ),
                      MarkerLayer(
                        markers: [
                          Marker(
                            point: LatLng(latitude!, longitude!),
                            width: 40,
                            height: 40,
                            child: const Icon(
                              Icons.location_pin,
                              color: Colors.red,
                              size: 40,
                            ),
                          ),
                        ],
                      ),
                    ],
                  )
                : Container(
                    color: colorScheme.surfaceContainerHighest.withValues(
                      alpha: 0.3,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.map_rounded,
                          size: 48,
                          color: colorScheme.outline.withValues(alpha: 0.4),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          locationStatus,
                          style: TextStyle(
                            color: colorScheme.onSurfaceVariant,
                            fontSize: 13,
                          ),
                        ),
                        if (isFetchingLocation)
                          const Padding(
                            padding: EdgeInsets.only(top: 16),
                            child: SizedBox(
                              height: 20,
                              width: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
        ),
        if (showUpdateButton) ...[
          const SizedBox(height: 16),
          OutlinedButton.icon(
            onPressed: isFetchingLocation ? null : onUpdatePressed,
            icon: isFetchingLocation
                ? const SizedBox(
                    height: 18,
                    width: 18,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.my_location_rounded, size: 18),
            label: Text(updateButtonText),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(double.infinity, 48),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(6),
              ),
            ),
          ),
        ],
      ],
    );
  }
}
