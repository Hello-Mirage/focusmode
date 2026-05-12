import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';
import '../providers/app_provider.dart';

class DaemonStatusBar extends StatelessWidget {
  const DaemonStatusBar({super.key});

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final online = provider.daemonOnline;

    return Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: const BoxDecoration(
        border: Border(top: BorderSide(color: Color(0xFF1E293B))),
      ),
      child: Row(
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(
              color: online ? const Color(0xFF22C55E) : const Color(0xFFEF4444),
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: (online
                          ? const Color(0xFF22C55E)
                          : const Color(0xFFEF4444))
                      .withOpacity(0.5),
                  blurRadius: 6,
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            online ? 'Daemon online · localhost:27463' : 'Daemon offline — start DeepFocus as Administrator',
            style: GoogleFonts.inter(
              fontSize: 11,
              color: online
                  ? const Color(0xFF22C55E)
                  : const Color(0xFFEF4444),
            ),
          ),
          const Spacer(),
          Text(
            'DeepFocus v1.0',
            style: GoogleFonts.inter(
              fontSize: 11,
              color: const Color(0xFF334155),
            ),
          ),
        ],
      ),
    );
  }
}
