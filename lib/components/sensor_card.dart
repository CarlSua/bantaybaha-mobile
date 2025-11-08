import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class SensorCard extends StatelessWidget {
  final Map<String, dynamic> sensor;
  final VoidCallback onTap;
  const SensorCard({required this.sensor, required this.onTap, super.key});

  @override
  Widget build(BuildContext context) {
    Color statusColor;
    switch (sensor['status']) {
      case 'HIGH':
        statusColor = Colors.redAccent;
        break;
      case 'MEDIUM':
        statusColor = Colors.orangeAccent;
        break;
      case 'LOW':
      default:
        statusColor = Colors.green;
    }
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          color: const Color(0xFFEAF4FB),
          borderRadius: BorderRadius.circular(22),
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFEAF4FB), Color(0xFFFFFFFF)],
          ),
          boxShadow: [
            // Outer shadow
            BoxShadow(
              color: Colors.blueGrey.withValues(alpha: 0.10),
              blurRadius: 18,
              offset: const Offset(8, 8),
            ),
            // Inner shadow (simulated)
            BoxShadow(
              color: Colors.white.withValues(alpha: 0.8),
              blurRadius: 6,
              offset: const Offset(-6, -6),
              spreadRadius: -4,
            ),
          ],
        ),
        child: Row(
          children: [
            Icon(
              sensor['status'] == 'HIGH'
                  ? Icons.warning
                  : sensor['status'] == 'MEDIUM'
                  ? Icons.water_drop
                  : Icons.sensors,
              color: statusColor,
              size: 26,
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    sensor['name'],
                    style: GoogleFonts.poppins(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: Colors.blue[900],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      _MetricChip(
                        label: 'WL',
                        value: '${sensor['waterLevel']}m',
                        color: Colors.blue[700]!,
                      ),
                      const SizedBox(width: 6),
                      _MetricChip(
                        label: 'RP',
                        value: '${sensor['rainPrecipitation']}mm',
                        color: Colors.indigo[600]!,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: statusColor.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                sensor['status'],
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: statusColor,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetricChip extends StatelessWidget {
  final String label;
  final String value;
  final Color color;
  const _MetricChip({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: GoogleFonts.nunito(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
          const SizedBox(width: 4),
          Text(
            value,
            style: GoogleFonts.nunito(fontSize: 11, color: Colors.black87),
          ),
        ],
      ),
    );
  }
}
