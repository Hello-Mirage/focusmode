import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:google_fonts/google_fonts.dart';

import '../providers/app_provider.dart';

class SiteCard extends StatefulWidget {
  final String domain;
  final bool isActive;

  const SiteCard({super.key, required this.domain, required this.isActive});

  @override
  State<SiteCard> createState() => _SiteCardState();
}

class _SiteCardState extends State<SiteCard>
    with SingleTickerProviderStateMixin {
  bool _hovered = false;
  late AnimationController _deleteCtrl;
  late Animation<double> _deleteAnim;

  @override
  void initState() {
    super.initState();
    _deleteCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 200),
    );
    _deleteAnim = CurvedAnimation(parent: _deleteCtrl, curve: Curves.easeOut);
  }

  @override
  void dispose() {
    _deleteCtrl.dispose();
    super.dispose();
  }

  String _getInitial() {
    final clean = widget.domain
        .replaceAll(RegExp(r'^(https?://)?(www\.)?'), '')
        .trim();
    return clean.isNotEmpty ? clean[0].toUpperCase() : '?';
  }

  Color _getDomainColor() {
    final colors = [
      const Color(0xFF7C3AED),
      const Color(0xFF2563EB),
      const Color(0xFF059669),
      const Color(0xFFD97706),
      const Color(0xFFDC2626),
      const Color(0xFF7C3AED),
      const Color(0xFF0891B2),
    ];
    final idx = widget.domain.codeUnits.fold(0, (a, b) => a + b) % colors.length;
    return colors[idx];
  }

  Future<void> _confirmDelete() async {
    final provider = context.read<AppProvider>();
    final confirmed = await showDialog<bool>(
      context: context,
      barrierColor: Colors.black.withOpacity(0.5),
      builder: (_) => AlertDialog(
        backgroundColor: const Color(0xFF0F1629),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFF1E293B)),
        ),
        title: Text(
          'Remove Site',
          style: GoogleFonts.inter(
            fontWeight: FontWeight.w700,
            color: const Color(0xFFF1F5F9),
          ),
        ),
        content: Text(
          'Remove ${widget.domain} from the blocked list?',
          style: GoogleFonts.inter(
            color: const Color(0xFF94A3B8),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(
              'Cancel',
              style: GoogleFonts.inter(color: const Color(0xFF64748B)),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(
              'Remove',
              style: GoogleFonts.inter(color: const Color(0xFFEF4444)),
            ),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      await provider.removeSite(widget.domain);
    }
  }

  @override
  Widget build(BuildContext context) {
    final accent = _getDomainColor();
    final initial = _getInitial();

    return MouseRegion(
      onEnter: (_) {
        setState(() => _hovered = true);
        _deleteCtrl.forward();
      },
      onExit: (_) {
        setState(() => _hovered = false);
        _deleteCtrl.reverse();
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: _hovered
              ? const Color(0xFF0F1629)
              : const Color(0xFF0A111F),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: _hovered
                ? accent.withOpacity(0.3)
                : const Color(0xFF1E293B),
          ),
          boxShadow: _hovered
              ? [
                  BoxShadow(
                    color: accent.withOpacity(0.1),
                    blurRadius: 16,
                    spreadRadius: 2,
                  )
                ]
              : [],
        ),
        child: Row(
          children: [
            // Domain avatar
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: accent.withOpacity(0.15),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: accent.withOpacity(0.25)),
              ),
              alignment: Alignment.center,
              child: Text(
                initial,
                style: GoogleFonts.inter(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: accent,
                ),
              ),
            ),
            const SizedBox(width: 12),
            // Domain name + status
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    widget.domain,
                    style: GoogleFonts.inter(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFFF1F5F9),
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Container(
                        width: 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: widget.isActive
                              ? const Color(0xFF22C55E)
                              : const Color(0xFF64748B),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        widget.isActive ? 'Blocking' : 'Inactive',
                        style: GoogleFonts.inter(
                          fontSize: 11,
                          color: widget.isActive
                              ? const Color(0xFF22C55E)
                              : const Color(0xFF64748B),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Delete button (appears on hover)
            FadeTransition(
              opacity: _deleteAnim,
              child: ScaleTransition(
                scale: _deleteAnim,
                child: GestureDetector(
                  onTap: _confirmDelete,
                  child: Container(
                    width: 28,
                    height: 28,
                    decoration: BoxDecoration(
                      color: const Color(0xFFEF4444).withOpacity(0.12),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: const Color(0xFFEF4444).withOpacity(0.2),
                      ),
                    ),
                    child: const Icon(
                      Icons.delete_outline_rounded,
                      size: 14,
                      color: Color(0xFFEF4444),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
