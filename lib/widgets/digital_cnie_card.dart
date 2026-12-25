import 'dart:math' as math;
import 'dart:typed_data';

import 'package:annex/models/cnie_ocr_models.dart';
import 'package:material_ui/material_ui.dart';

/// Responsive, interactive digital preview styled after the Moroccan CNIE v2 layout
/// and populated dynamically from verified NFC chip data.
///
/// - Visibly marked `"APERÇU NUMÉRIQUE — معاينة رقمية"`
/// - Never reproduces official security features, signatures, or official seals
/// - Tap card (or flip button) for smooth 3D Recto <-> Verso animation
class DigitalCnieCard extends StatefulWidget {
  const DigitalCnieCard({
    super.key,
    required this.record,
    this.photoBytes,
    this.isVerified = false,
  });

  final CnieDocumentRecord record;
  final Uint8List? photoBytes;
  final bool isVerified;

  @override
  State<DigitalCnieCard> createState() => _DigitalCnieCardState();
}

class _DigitalCnieCardState extends State<DigitalCnieCard>
    with SingleTickerProviderStateMixin {
  late final AnimationController _flipController;
  late final Animation<double> _flipAnimation;
  bool _showingBack = false;

  @override
  void initState() {
    super.initState();
    _flipController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 450),
    );
    _flipAnimation = CurvedAnimation(
      parent: _flipController,
      curve: Curves.easeInOutCubic,
    );
  }

  @override
  void dispose() {
    _flipController.dispose();
    super.dispose();
  }

  void _toggleSide() {
    if (_showingBack) {
      _flipController.reverse();
    } else {
      _flipController.forward();
    }
    setState(() => _showingBack = !_showingBack);
  }

  @override
  Widget build(BuildContext context) {
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            GestureDetector(
              onTap: _toggleSide,
              child: AnimatedBuilder(
                animation: _flipAnimation,
                builder: (context, _) {
                  final angle = _flipAnimation.value * math.pi;
                  final isBack = angle > (math.pi / 2);
                  final transform = Matrix4.identity()
                    ..setEntry(3, 2, 0.0012)
                    ..rotateY(angle);
                  if (isBack) {
                    transform.rotateY(math.pi);
                  }
                  return Transform(
                    alignment: Alignment.center,
                    transform: transform,
                    child: isBack ? _buildBack(context) : _buildFront(context),
                  );
                },
              ),
            ),
            const SizedBox(height: 6),
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton.icon(
                onPressed: _toggleSide,
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                ),
                icon: const Icon(Icons.flip_rounded, size: 16),
                label: Text(
                  _showingBack
                      ? 'Recto • الوجه الأمامي'
                      : 'Verso • الوجه الخلفي',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildCardShell({
    required BuildContext context,
    required Widget child,
  }) {
    return AspectRatio(
      aspectRatio: 1.586,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth;
          final scale = (w / 360.0).clamp(0.76, 1.32);
          return Container(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(14 * scale),
              border: Border.all(color: const Color(0xFFB4CCB8), width: 1.2),
              gradient: const LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  Color(0xFFE7F0E4), // Soft mint-ivory left
                  Color(0xFFF3EFEF), // Soft pastel neutral center
                  Color(0xFFDFEDE0), // Soft pastel mint-green right
                ],
                stops: [0.0, 0.52, 1.0],
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.09),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            clipBehavior: Clip.antiAlias,
            child: Directionality(
              // Physical CNIE layout has fixed left/center/right geometry.
              textDirection: TextDirection.ltr,
              child: Stack(
                children: [
                  // Top pastel rose-pink header band matching the CNIE v2 specimen
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    height: constraints.maxHeight * 0.21,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            const Color(0xFFF3D4DD).withValues(alpha: 0.88),
                            const Color(0xFFF7E4E9).withValues(alpha: 0.45),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ),
                  ),
                  // Subtle pastel green geometric panel on right side (non-official)
                  Positioned(
                    top: constraints.maxHeight * 0.23,
                    right: w * 0.09,
                    width: w * 0.24,
                    bottom: constraints.maxHeight * 0.14,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: const Color(0xFFCBE2CC).withValues(alpha: 0.42),
                        borderRadius: BorderRadius.only(
                          topLeft: Radius.circular(18 * scale),
                          topRight: Radius.circular(6 * scale),
                          bottomLeft: Radius.circular(6 * scale),
                          bottomRight: Radius.circular(6 * scale),
                        ),
                      ),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      12 * scale,
                      8 * scale,
                      12 * scale,
                      8 * scale,
                    ),
                    child: DefaultTextStyle.merge(
                      style: const TextStyle(color: Color(0xFF1D2420)),
                      child: child,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSpecimenTopHeader(double scale, {required String sideTag}) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'ROYAUME DU MAROC',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 9.2 * scale,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.3,
                  color: const Color(0xFF222925),
                ),
              ),
              Text(
                'CARTE NATIONALE D\'IDENTITÉ',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 7.4 * scale,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF333D38),
                ),
              ),
            ],
          ),
        ),
        SizedBox(width: 4 * scale),
        Container(
          padding: EdgeInsets.symmetric(
            horizontal: 6 * scale,
            vertical: 2.5 * scale,
          ),
          decoration: BoxDecoration(
            color: const Color(0xFF0A5C3F).withValues(alpha: 0.12),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: const Color(0xFF0A5C3F).withValues(alpha: 0.30),
              width: 0.8,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                widget.isVerified
                    ? Icons.verified_user_outlined
                    : Icons.preview_outlined,
                size: 10 * scale,
                color: const Color(0xFF0A5C3F),
              ),
              SizedBox(width: 3 * scale),
              Text(
                sideTag,
                style: TextStyle(
                  fontSize: 7.5 * scale,
                  fontWeight: FontWeight.w800,
                  color: const Color(0xFF0A5C3F),
                ),
              ),
            ],
          ),
        ),
        SizedBox(width: 4 * scale),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                'المملكة المغربية',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  fontSize: 9.8 * scale,
                  fontWeight: FontWeight.w900,
                  color: const Color(0xFF222925),
                ),
              ),
              Text(
                'البطاقة الوطنية للتعريف',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textDirection: TextDirection.rtl,
                style: TextStyle(
                  fontSize: 7.8 * scale,
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF333D38),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildDigitalPreviewPill(double scale) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 7 * scale, vertical: 2 * scale),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.72),
        borderRadius: BorderRadius.circular(4 * scale),
        border: Border.all(
          color: const Color(0xFF0A5C3F).withValues(alpha: 0.25),
          width: 0.7,
        ),
      ),
      child: Text(
        'APERÇU NUMÉRIQUE — معاينة رقمية',
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 7.6 * scale,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.25,
          color: const Color(0xFF0A5C3F),
        ),
      ),
    );
  }

  Widget _buildFront(BuildContext context) {
    final r = widget.record;
    return _buildCardShell(
      context: context,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final scale = (constraints.maxWidth / 340.0).clamp(0.76, 1.32);
          final cinDisplay = _val(r.cinNumber ?? r.documentNumber);
          final dobDisplay = _formatCardDate(r.birthDate);
          final expDisplay = _formatCardDate(r.expiryDate);
          final placeFr = r.birthPlaceFr?.trim();
          final placeAr = r.birthPlaceAr?.trim();

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildSpecimenTopHeader(scale, sideTag: 'RECTO'),
              SizedBox(height: 6 * scale),
              Expanded(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Left: Large DG2 Portrait
                    Expanded(
                      flex: 31,
                      child: Padding(
                        padding: EdgeInsets.only(
                          top: 2 * scale,
                          bottom: 2 * scale,
                          right: 6 * scale,
                        ),
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.60),
                            borderRadius: BorderRadius.circular(8 * scale),
                            border: Border.all(
                              color: const Color(0xFFA7BFA9),
                              width: 0.9,
                            ),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child:
                              widget.photoBytes != null &&
                                  widget.photoBytes!.isNotEmpty
                              ? Image.memory(
                                  widget.photoBytes!,
                                  fit: BoxFit.cover,
                                  cacheWidth: 320,
                                  gaplessPlayback: true,
                                  filterQuality: FilterQuality.medium,
                                  errorBuilder: (_, _, _) => Icon(
                                    Icons.person_outline,
                                    size: 32 * scale,
                                    color: const Color(0xFF5A7566),
                                  ),
                                )
                              : Icon(
                                  Icons.person_outline,
                                  size: 32 * scale,
                                  color: const Color(0xFF5A7566),
                                ),
                        ),
                      ),
                    ),
                    // Center & Right: Specimen bilingual positioning
                    Expanded(
                      flex: 69,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          // Surname: French center-left | Arabic right
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Expanded(
                                child: Text(
                                  _val(r.lastNameFr, upper: true),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10.6 * scale,
                                    fontWeight: FontWeight.w800,
                                    color: const Color(0xFF1A221E),
                                  ),
                                ),
                              ),
                              SizedBox(width: 6 * scale),
                              Expanded(
                                child: Text(
                                  _val(r.lastNameAr),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.right,
                                  textDirection: TextDirection.rtl,
                                  style: TextStyle(
                                    fontSize: 11.4 * scale,
                                    fontWeight: FontWeight.w800,
                                    color: const Color(0xFF1A221E),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          // First name: French center-left | Arabic right
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Expanded(
                                child: Text(
                                  _val(r.firstNameFr, upper: true),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 10.6 * scale,
                                    fontWeight: FontWeight.w800,
                                    color: const Color(0xFF1A221E),
                                  ),
                                ),
                              ),
                              SizedBox(width: 6 * scale),
                              Expanded(
                                child: Text(
                                  _val(r.firstNameAr),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.right,
                                  textDirection: TextDirection.rtl,
                                  style: TextStyle(
                                    fontSize: 11.4 * scale,
                                    fontWeight: FontWeight.w800,
                                    color: const Color(0xFF1A221E),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          // Date of birth: "Né(e) le" | DD/MM/YYYY in center-right | Arabic label right
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Text(
                                'Né(e) le',
                                style: TextStyle(
                                  fontSize: 7.8 * scale,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF3E4A43),
                                ),
                              ),
                              SizedBox(width: 6 * scale),
                              Expanded(
                                child: Text(
                                  dobDisplay,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontSize: 10.2 * scale,
                                    fontWeight: FontWeight.w800,
                                    fontFamily: 'monospace',
                                    color: const Color(0xFF1A221E),
                                  ),
                                ),
                              ),
                              SizedBox(width: 6 * scale),
                              Text(
                                'تاريخ الازدياد',
                                textDirection: TextDirection.rtl,
                                style: TextStyle(
                                  fontSize: 8.2 * scale,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFF3E4A43),
                                ),
                              ),
                            ],
                          ),
                          // Birthplace: "à ..." left | "بـ ..." right
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Expanded(
                                child: Text(
                                  placeFr != null && placeFr.isNotEmpty
                                      ? 'à ${placeFr.toUpperCase()}'
                                      : '—',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 9.8 * scale,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF1A221E),
                                  ),
                                ),
                              ),
                              SizedBox(width: 6 * scale),
                              Expanded(
                                child: Text(
                                  placeAr != null && placeAr.isNotEmpty
                                      ? 'ب $placeAr'
                                      : '—',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.right,
                                  textDirection: TextDirection.rtl,
                                  style: TextStyle(
                                    fontSize: 10.4 * scale,
                                    fontWeight: FontWeight.w700,
                                    color: const Color(0xFF1A221E),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          // Clear digital preview notice (replaces official signature/seal area)
                          Align(
                            alignment: Alignment.centerLeft,
                            child: _buildDigitalPreviewPill(scale),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 5 * scale),
              // Bottom left: N° CIN رقم | Bottom right: Valable jusqu'au DD/MM/YYYY صالحة إلى غاية
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          'N°',
                          style: TextStyle(
                            fontSize: 8.2 * scale,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF3E4A43),
                          ),
                        ),
                        SizedBox(width: 5 * scale),
                        Flexible(
                          child: Text(
                            cinDisplay,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.4 * scale,
                              fontWeight: FontWeight.w900,
                              fontFamily: 'monospace',
                              letterSpacing: 0.4,
                              color: const Color(0xFF18221D),
                            ),
                          ),
                        ),
                        SizedBox(width: 5 * scale),
                        Text(
                          'رقم',
                          textDirection: TextDirection.rtl,
                          style: TextStyle(
                            fontSize: 8.4 * scale,
                            fontWeight: FontWeight.w700,
                            color: const Color(0xFF3E4A43),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(width: 8 * scale),
                  Flexible(
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Flexible(
                          child: Text(
                            'Valable jusqu\'au',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 7.4 * scale,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF3E4A43),
                            ),
                          ),
                        ),
                        SizedBox(width: 4 * scale),
                        Text(
                          expDisplay,
                          style: TextStyle(
                            fontSize: 9.8 * scale,
                            fontWeight: FontWeight.w800,
                            fontFamily: 'monospace',
                            color: const Color(0xFF18221D),
                          ),
                        ),
                        SizedBox(width: 4 * scale),
                        Flexible(
                          child: Text(
                            'صالحة إلى غاية',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textDirection: TextDirection.rtl,
                            style: TextStyle(
                              fontSize: 7.8 * scale,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFF3E4A43),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildBack(BuildContext context) {
    final r = widget.record;
    return _buildCardShell(
      context: context,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final scale = (constraints.maxWidth / 340.0).clamp(0.76, 1.32);
          final fatherFr = r.fatherNameFr ?? r.fatherName;
          final motherFr = r.motherNameFr ?? r.motherName;
          final addrFr = r.addressFr ?? r.address;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _buildSpecimenTopHeader(scale, sideTag: 'VERSO'),
              SizedBox(height: 6 * scale),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    // Parentage (Father & Mother in FR + AR)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _CardField(
                                label: 'Fils / Fille de',
                                value: _val(fatherFr, upper: true),
                                scale: scale,
                              ),
                              SizedBox(height: 4 * scale),
                              _CardField(
                                label: 'Et de',
                                value: _val(motherFr, upper: true),
                                scale: scale,
                              ),
                            ],
                          ),
                        ),
                        SizedBox(width: 8 * scale),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              _CardField(
                                label: 'بن / بنت',
                                value: _val(r.fatherNameAr),
                                scale: scale,
                                rtl: true,
                              ),
                              SizedBox(height: 4 * scale),
                              _CardField(
                                label: 'و',
                                value: _val(r.motherNameAr),
                                scale: scale,
                                rtl: true,
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    // Address (FR + AR)
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _CardField(
                            label: 'Adresse',
                            value: _val(addrFr),
                            scale: scale,
                            maxLines: 2,
                          ),
                        ),
                        SizedBox(width: 8 * scale),
                        Expanded(
                          child: _CardField(
                            label: 'العنوان',
                            value: _val(r.addressAr),
                            scale: scale,
                            rtl: true,
                            maxLines: 2,
                          ),
                        ),
                      ],
                    ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: _buildDigitalPreviewPill(scale),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 5 * scale),
              // Bottom: Civil Registration Number + Gender
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    flex: 2,
                    child: _CardField(
                      label: 'N° État Civil • رقم الحالة المدنية',
                      value: _val(r.civilRegistrationNumber),
                      scale: scale,
                    ),
                  ),
                  SizedBox(width: 8 * scale),
                  Flexible(
                    child: _CardField(
                      label: 'Sexe • الجنس',
                      value: _val(r.gender),
                      scale: scale,
                      alignRight: true,
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }

  static String _formatCardDate(String? isoOrRaw) {
    final trimmed = isoOrRaw?.trim();
    if (trimmed == null || trimmed.isEmpty) return '—';
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$').firstMatch(trimmed);
    if (match != null) {
      return '${match.group(3)}/${match.group(2)}/${match.group(1)}';
    }
    return trimmed;
  }

  static String _val(String? raw, {bool upper = false}) {
    final trimmed = raw?.trim();
    if (trimmed == null || trimmed.isEmpty) return '—';
    return upper ? trimmed.toUpperCase() : trimmed;
  }
}

class _CardField extends StatelessWidget {
  const _CardField({
    required this.label,
    required this.value,
    required this.scale,
    this.rtl = false,
    this.alignRight = false,
    this.maxLines = 1,
  });

  final String label;
  final String value;
  final double scale;
  final bool rtl;
  final bool alignRight;
  final int maxLines;

  @override
  Widget build(BuildContext context) {
    final align = (rtl || alignRight) ? TextAlign.right : TextAlign.left;
    return Column(
      crossAxisAlignment: (rtl || alignRight)
          ? CrossAxisAlignment.end
          : CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          textAlign: align,
          style: TextStyle(
            fontSize: 7.3 * scale,
            fontWeight: FontWeight.w600,
            color: const Color(0xFF476354),
          ),
        ),
        Text(
          value,
          maxLines: maxLines,
          overflow: TextOverflow.ellipsis,
          textAlign: align,
          textDirection: rtl ? TextDirection.rtl : TextDirection.ltr,
          style: TextStyle(
            fontSize: 10.0 * scale,
            fontWeight: FontWeight.w800,
            height: 1.15,
            color: const Color(0xFF17261E),
          ),
        ),
      ],
    );
  }
}
