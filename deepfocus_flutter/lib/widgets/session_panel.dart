import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import '../providers/app_provider.dart';

class SessionPanel extends StatefulWidget {
  const SessionPanel({super.key});

  @override
  State<SessionPanel> createState() => _SessionPanelState();
}

class _SessionPanelState extends State<SessionPanel> {
  int _selectedMinutes = 25; // default: Pomodoro

  static const _presets = [
    (label: '15m', minutes: 15),
    (label: '25m', minutes: 25),
    (label: '45m', minutes: 45),
    (label: '1h', minutes: 60),
    (label: '2h', minutes: 120),
  ];

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final active = provider.sessionActive;

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: active
            ? const Color(0xFF7C3AED).withOpacity(0.08)
            : const Color(0xFF0F1629),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: active
              ? const Color(0xFF7C3AED).withOpacity(0.3)
              : const Color(0xFF1E293B),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                active
                    ? Icons.play_circle_rounded
                    : Icons.timer_outlined,
                color: active
                    ? const Color(0xFFA78BFA)
                    : const Color(0xFF64748B),
                size: 18,
              ),
              const SizedBox(width: 8),
              Text(
                'Focus Session',
                style: GoogleFonts.inter(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: active
                      ? const Color(0xFFA78BFA)
                      : const Color(0xFF94A3B8),
                ),
              ),
            ],
          ),

          if (!active) ...[
            const SizedBox(height: 12),
            // Duration presets
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: _presets.map((p) {
                final selected = p.minutes == _selectedMinutes;
                return GestureDetector(
                  onTap: () => setState(() => _selectedMinutes = p.minutes),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 150),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      color: selected
                          ? const Color(0xFF7C3AED).withOpacity(0.2)
                          : const Color(0xFF1E293B).withOpacity(0.6),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: selected
                            ? const Color(0xFF7C3AED).withOpacity(0.5)
                            : const Color(0xFF1E293B),
                      ),
                    ),
                    child: Text(
                      p.label,
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: selected
                            ? const Color(0xFFA78BFA)
                            : const Color(0xFF64748B),
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            const SizedBox(height: 12),
            // Start button
            SizedBox(
              width: double.infinity,
              child: GestureDetector(
                onTap: provider.loading
                    ? null
                    : () async {
                        if (provider.blockedSites.isEmpty) {
                          _showSnack(
                              context, 'Add at least one site first', false);
                          return;
                        }
                        final ok = await provider.startSession(
                            _selectedMinutes * 60);
                        if (mounted) {
                          _showSnack(
                              context,
                              ok
                                  ? 'Session started!'
                                  : provider.lastMessage ?? 'Error',
                              ok);
                        }
                      },
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF7C3AED), Color(0xFF6D28D9)],
                    ),
                    borderRadius: BorderRadius.circular(10),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF7C3AED).withOpacity(0.25),
                        blurRadius: 12,
                        offset: const Offset(0, 3),
                      ),
                    ],
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    provider.loading ? 'Starting...' : 'Start Focus',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          ] else ...[
            const SizedBox(height: 12),
            // Stop session button
            SizedBox(
              width: double.infinity,
              child: GestureDetector(
                onTap: provider.loading
                    ? null
                    : () async {
                        final ok = await provider.stopSession();
                        if (mounted) {
                          _showSnack(
                              context,
                              ok
                                  ? 'Session ended'
                                  : provider.lastMessage ?? 'Error',
                              ok);
                        }
                      },
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: const Color(0xFF1E293B),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: const Color(0xFF334155)),
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    'End Session',
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF94A3B8),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  void _showSnack(BuildContext context, String msg, bool success) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: GoogleFonts.inter(fontSize: 13)),
        backgroundColor: success
            ? const Color(0xFF059669)
            : const Color(0xFFDC2626),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        margin: const EdgeInsets.all(16),
        duration: const Duration(seconds: 3),
      ),
    );
  }
}
