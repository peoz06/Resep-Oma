import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import '../services/recipe_service.dart';
import '../theme/app_theme.dart';
import '../widgets/app_cached_image.dart';
import '../widgets/notifications_sheet.dart';

/// Header seragam untuk tiap halaman: judul di kiri, lalu ikon notifikasi
/// (dengan penanda belum dibaca) dan avatar di kanan.
class PageHeader extends StatefulWidget {
  final String title;
  final String? userId;
  final String? avatarUrl;
  final VoidCallback? onAvatarTap;

  /// Saat false, header tidak berlangganan notifikasi belum-dibaca.
  /// Dipakai di Beranda agar lonceng sapaan di bawahnya tetap satu-satunya
  /// sumber penanda (mencegah query notifikasi ganda).
  final bool showUnreadIndicator;

  const PageHeader({
    super.key,
    required this.title,
    this.userId,
    this.avatarUrl,
    this.onAvatarTap,
    this.showUnreadIndicator = true,
  });

  @override
  State<PageHeader> createState() => _PageHeaderState();
}

class _PageHeaderState extends State<PageHeader> {
  Stream<QuerySnapshot<Map<String, dynamic>>>? _unreadNotifications;

  @override
  void initState() {
    super.initState();
    _syncUnreadStream();
  }

  @override
  void didUpdateWidget(covariant PageHeader oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId ||
        oldWidget.showUnreadIndicator != widget.showUnreadIndicator) {
      _syncUnreadStream();
    }
  }

  void _syncUnreadStream() {
    _unreadNotifications =
        widget.showUnreadIndicator && widget.userId != null && RecipeService.isReady
            ? RecipeService.watchNotifications(widget.userId!, unreadOnly: true)
            : null;
  }

  Widget _buildAvatar() {
    final hasPhoto = widget.avatarUrl?.isNotEmpty == true;
    final avatar = hasPhoto
        ? AppCachedImage(
            imageUrl: widget.avatarUrl!,
            width: 40,
            height: 40,
            isCircle: true,
          )
        : Container(
            width: 40,
            height: 40,
            decoration: const BoxDecoration(
              color: AppColors.primary,
              shape: BoxShape.circle,
            ),
            child:
                const Icon(Icons.person, color: Colors.white, size: 24),
          );

    if (widget.onAvatarTap == null) return avatar;
    return InkWell(
      onTap: widget.onAvatarTap,
      customBorder: const CircleBorder(),
      child: avatar,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            widget.title,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.headlineLarge,
          ),
        ),
        Stack(
          children: [
            IconButton(
              tooltip: 'Notifikasi',
              onPressed: () =>
                  NotificationsSheet.show(context, uid: widget.userId),
              icon: const Icon(Icons.notifications_outlined, size: 24),
            ),
            if (widget.showUnreadIndicator &&
                widget.userId != null &&
                RecipeService.isReady)
              StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                stream: _unreadNotifications,
                builder: (context, snap) =>
                    snap.data?.docs.isNotEmpty == true
                        ? Positioned(
                            top: 8,
                            right: 8,
                            child: Container(
                              width: 8,
                              height: 8,
                              decoration: const BoxDecoration(
                                color: AppColors.primary,
                                shape: BoxShape.circle,
                              ),
                            ),
                          )
                        : const SizedBox.shrink(),
              ),
          ],
        ),
        const SizedBox(width: 4),
        _buildAvatar(),
      ],
    );
  }
}
