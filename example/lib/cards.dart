import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:tilt_shine_card/tilt_shine_card.dart';

/// The card from the getting-started guide.
class PremiumCard extends StatelessWidget {
  const PremiumCard({super.key});

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF122717), Color(0xFF345747)],
        ),
      ),
      child: Center(
        child: Text(
          'Premium Card',
          style: TextStyle(
            color: Colors.white,
            fontSize: 28,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

/// A black membership card with gold details, for the metallic shine.
class MembershipCard extends StatelessWidget {
  const MembershipCard({super.key});

  static const _gold = Color(0xFFE6C35C);

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF2B2B2B), Color(0xFF0D0D0D), Color(0xFF1E1A12)],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'AURUM',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: _gold,
                      fontSize: 22,
                      letterSpacing: 6,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Icon(
                  Icons.contactless_outlined,
                  color: _gold.withValues(alpha: 0.8),
                ),
              ],
            ),
            const Spacer(),
            Container(
              width: 46,
              height: 34,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(6),
                gradient: const LinearGradient(
                  colors: [Color(0xFFF5E19C), Color(0xFFB8913A)],
                ),
              ),
            ),
            const SizedBox(height: 18),
            const FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                '4821  0093  7716  2045',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  letterSpacing: 2,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'GOLD MEMBER',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.7),
                      letterSpacing: 2,
                      fontSize: 11,
                    ),
                  ),
                ),
                const Text(
                  '12/30',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

/// A collectible creature card, for the holographic shine.
class CollectibleCard extends StatelessWidget {
  const CollectibleCard({super.key});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [Color(0xFF5B6CD8), Color(0xFF8E7FD6), Color(0xFFC7B7E8)],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Row(
              children: [
                Expanded(
                  child: Text(
                    'Nebula Drake',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                Text(
                  'HP 140',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Expanded(
              child: Container(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.white70, width: 2),
                  gradient: const RadialGradient(
                    colors: [Color(0xFF2A1B5C), Color(0xFF0B0A24)],
                  ),
                ),
                child: const Center(
                  child: Icon(
                    Icons.auto_awesome,
                    size: 96,
                    color: Color(0xFFFFE082),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 10),
            const _Move(name: 'Starfall', damage: '90'),
            const SizedBox(height: 6),
            const _Move(name: 'Cosmic Veil', damage: '40'),
            const SizedBox(height: 8),
            const Text(
              'No. 042  ·  Rare Holo',
              textAlign: TextAlign.right,
              style: TextStyle(color: Colors.black54, fontSize: 10),
            ),
          ],
        ),
      ),
    );
  }
}

class _Move extends StatelessWidget {
  const _Move({required this.name, required this.damage});

  final String name;
  final String damage;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        const Icon(Icons.bolt, size: 18, color: Color(0xFF3A2E7A)),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: Color(0xFF221A4D),
            ),
          ),
        ),
        Text(
          damage,
          style: const TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 16,
            color: Color(0xFF221A4D),
          ),
        ),
      ],
    );
  }
}

/// Layers that move independently with [TiltParallax].
class ParallaxCard extends StatelessWidget {
  const ParallaxCard({super.key});

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const TiltParallax(
          depth: -14,
          scale: 1.12,
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFF0F2027),
                  Color(0xFF203A43),
                  Color(0xFFFF8A65),
                ],
              ),
            ),
          ),
        ),
        const TiltParallax(
          depth: -6,
          child: Align(
            alignment: Alignment(0.45, -0.15),
            child: CircleAvatar(radius: 34, backgroundColor: Color(0xFFFFCC80)),
          ),
        ),
        TiltParallax(
          depth: 8,
          scale: 1.06,
          child: CustomPaint(painter: _MountainPainter()),
        ),
        const TiltParallax(
          depth: 22,
          child: Padding(
            padding: EdgeInsets.all(22),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'PARALLAX',
                  style: TextStyle(
                    color: Colors.white70,
                    letterSpacing: 4,
                    fontSize: 12,
                  ),
                ),
                SizedBox(height: 6),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    'Into the\nAlpenglow',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 30,
                      height: 1.05,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _MountainPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final back = Path()
      ..moveTo(-20, h)
      ..lineTo(-20, h * 0.68)
      ..lineTo(w * 0.25, h * 0.5)
      ..lineTo(w * 0.5, h * 0.66)
      ..lineTo(w * 0.78, h * 0.46)
      ..lineTo(w + 20, h * 0.62)
      ..lineTo(w + 20, h)
      ..close();
    canvas.drawPath(back, Paint()..color = const Color(0xFF37474F));
    final front = Path()..moveTo(-20, h);
    for (var i = 0; i <= 12; i++) {
      final x = -20 + (w + 40) * i / 12;
      final y = h * (0.78 + 0.06 * math.sin(i * 1.7));
      front.lineTo(x, y);
    }
    front
      ..lineTo(w + 20, h)
      ..close();
    canvas.drawPath(front, Paint()..color = const Color(0xFF1C262B));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// Only the emblem and title shine, using [TiltShine] masks.
class SelectiveShineCard extends StatelessWidget {
  const SelectiveShineCard({super.key});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(color: Color(0xFF14161C)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            const Spacer(),
            const TiltShine(
              shine: ShineConfig.gold(intensity: 0.95),
              child: Icon(Icons.shield, size: 110, color: Color(0xFFC9A227)),
            ),
            const SizedBox(height: 14),
            const TiltShine(
              shine: ShineConfig.holographic(intensity: 0.85),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(
                  'EMBLEM',
                  style: TextStyle(
                    color: Color(0xFFDDDDDD),
                    fontSize: 34,
                    letterSpacing: 8,
                    fontWeight: FontWeight.w900,
                  ),
                ),
              ),
            ),
            const Spacer(),
            Text(
              'Only the emblem and title shine.',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: Colors.white.withValues(alpha: 0.5),
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The back of the collectible card, shown when it is spun around.
class CardBack extends StatelessWidget {
  const CardBack({super.key});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: RadialGradient(
          colors: [Color(0xFF3B2A8C), Color(0xFF150F3A)],
        ),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          CustomPaint(painter: _BackPatternPainter()),
          Center(
            child: Container(
              width: 120,
              height: 120,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0xFFFFE082), width: 3),
                color: const Color(0xFF221A4D),
              ),
              child: const Icon(
                Icons.auto_awesome,
                size: 56,
                color: Color(0xFFFFE082),
              ),
            ),
          ),
          const Align(
            alignment: Alignment(0, 0.82),
            child: Text(
              'NEBULA  TCG',
              style: TextStyle(
                color: Color(0xFFFFE082),
                letterSpacing: 4,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _BackPatternPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0x33FFE082)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        (Offset.zero & size).deflate(10),
        const Radius.circular(12),
      ),
      paint,
    );
    final c = size.center(Offset.zero);
    for (var r = 30.0; r < size.longestSide; r += 22) {
      canvas.drawCircle(c, r, paint);
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

/// The back of the membership card: a magnetic stripe and signature panel.
class MembershipCardBack extends StatelessWidget {
  const MembershipCardBack({super.key});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF1E1A12), Color(0xFF0D0D0D), Color(0xFF2B2B2B)],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SizedBox(height: 28),
          Container(height: 44, color: Colors.black),
          Padding(
            padding: const EdgeInsets.all(20),
            child: Row(
              children: [
                Expanded(
                  child: Container(height: 34, color: const Color(0xFFEDE7D9)),
                ),
                const SizedBox(width: 10),
                const Text(
                  '731',
                  style: TextStyle(color: Colors.white70, fontSize: 13),
                ),
              ],
            ),
          ),
          const Spacer(),
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 0, 20, 16),
            child: Text(
              'AURUM',
              textAlign: TextAlign.right,
              style: TextStyle(
                color: Color(0xFFE6C35C),
                letterSpacing: 6,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A wide event ticket with a tear-off stub.
class TicketCard extends StatelessWidget {
  const TicketCard({super.key});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF2A1240), Color(0xFF0B1630)],
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        child: Row(
          children: [
            const Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'ADMIT ONE',
                      style: TextStyle(
                        color: Color(0xFFFFD740),
                        fontSize: 11,
                        letterSpacing: 3,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      'Starlight Night',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    Text(
                      'Row C  ·  Seat 14',
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 14),
            // The perforation.
            Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                for (var i = 0; i < 9; i++)
                  Container(width: 2, height: 4, color: Colors.white38),
              ],
            ),
            const SizedBox(width: 14),
            const Icon(Icons.qr_code_2, size: 56, color: Colors.white),
          ],
        ),
      ),
    );
  }
}

/// A small round badge.
class BadgeCard extends StatelessWidget {
  const BadgeCard({super.key});

  @override
  Widget build(BuildContext context) {
    return const DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFF46515E), Color(0xFF1A1F26)],
        ),
      ),
      child: Padding(
        padding: EdgeInsets.all(26),
        child: FittedBox(
          child: Column(
            children: [
              Icon(Icons.military_tech, size: 60, color: Color(0xFFCFE8EF)),
              Text(
                'LEVEL 7',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 13,
                  letterSpacing: 2,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
