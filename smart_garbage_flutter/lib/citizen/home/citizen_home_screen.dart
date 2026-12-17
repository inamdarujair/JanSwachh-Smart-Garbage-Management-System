import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../core/auth_provider.dart';
import '../../shared/components/section_header.dart';
import '../../shared/components/status_badge.dart';
import '../../shared/providers/complaint_provider.dart';
import '../complaints/report_garbage_screen.dart';
import '../complaints/my_complaints_screen.dart';
import '../complaints/complaint_details_screen.dart';
import '../map/citizen_map_screen.dart';
import '../profile/citizen_profile_screen.dart';
import '../chatbot/chatbot_screen.dart';
import '../quiz/quiz_screen.dart';

class CitizenHomeScreen extends ConsumerWidget {
  const CitizenHomeScreen({super.key});

  Future<void> _logout(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppTheme.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Logout', style: TextStyle(fontWeight: FontWeight.bold)),
        content: const Text('Are you sure you want to logout?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppTheme.error,
              foregroundColor: Colors.white,
              minimumSize: const Size(80, 40),
            ),
            child: const Text('Logout'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      ref.read(authProvider.notifier).logout();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final complaintState = ref.watch(complaintListProvider);
    final user = ref.watch(authProvider).user;

    return Scaffold(
      backgroundColor: AppTheme.background,
      body: CustomScrollView(
        slivers: [
          // Premium Header
          SliverAppBar(
            expandedHeight: 280,
            pinned: true,
            backgroundColor: AppTheme.primary,
            elevation: 0,
            scrolledUnderElevation: 0,
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    colors: [AppTheme.primaryDark, AppTheme.primary],
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                  ),
                ),
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 24.0, vertical: 24.0),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Icon(Icons.eco_rounded, color: Colors.white, size: 28),
                        ),
                        const SizedBox(height: 20),
                        Text(
                          'Together, let\'s make\nour city cleaner.',
                          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                                height: 1.2,
                                letterSpacing: -0.5,
                              ),
                        ),
                        const SizedBox(height: 24),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            title: InkWell(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (context) => const CitizenProfileScreen()),
                );
              },
              borderRadius: BorderRadius.circular(8),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: Colors.white.withValues(alpha: 0.2),
                    radius: 20,
                    backgroundImage: AppConstants.getAvatarProvider(user?.avatarUrl),
                    child: AppConstants.getAvatarProvider(user?.avatarUrl) == null
                        ? Text(
                            user?.name.isNotEmpty == true ? user!.name.substring(0, 1).toUpperCase() : 'C',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'Hi, ${user?.name ?? 'Citizen'}',
                        style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                      ),
                      Text(
                        'My Profile',
                        style: TextStyle(
                          fontSize: 12,
                          color: Colors.white.withValues(alpha: 0.8),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.logout_rounded, color: Colors.white),
                tooltip: 'Logout',
                onPressed: () => _logout(context, ref),
              ),
              const SizedBox(width: 8),
            ],
          ),

          // Body Content
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 32, 20, 120), // Bottom padding for floating nav
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SectionHeader(
                    title: 'Quick Actions',
                    subtitle: 'What would you like to do today?',
                  ),
                  const SizedBox(height: 16),
                  
                  // Quick Actions Grid (Redesigned)
                  Row(
                    children: [
                      Expanded(
                        child: _buildActionCard(
                          context,
                          title: 'Report\nGarbage',
                          icon: Icons.add_a_photo_rounded,
                          color: AppTheme.primary,
                          iconColor: Colors.white,
                          textColor: Colors.white,
                          onTap: () {
                            Navigator.push(context, MaterialPageRoute(builder: (context) => const ReportGarbageScreen()));
                          },
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _buildActionCard(
                          context,
                          title: 'Cleanliness\nHotspots',
                          icon: Icons.local_fire_department_rounded,
                          color: AppTheme.surface,
                          iconColor: AppTheme.primary,
                          textColor: AppTheme.onBackground,
                          badge: 'LIVE',
                          onTap: () {
                            Navigator.push(context, MaterialPageRoute(builder: (context) => const CitizenMapScreen()));
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _buildActionCard(
                          context,
                          title: 'My\nComplaints',
                          icon: Icons.track_changes_rounded,
                          color: AppTheme.surface,
                          iconColor: AppTheme.secondary,
                          textColor: AppTheme.onBackground,
                          onTap: () {
                            Navigator.push(context, MaterialPageRoute(builder: (context) => const MyComplaintsScreen()));
                          },
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: _buildActionCard(
                          context,
                          title: 'AI\nAssistant',
                          icon: Icons.auto_awesome_rounded,
                          color: AppTheme.surface,
                          iconColor: const Color(0xFF8B5CF6), // Subtle Purple for AI
                          textColor: AppTheme.onBackground,
                          badge: 'GEMINI',
                          onTap: () {
                            Navigator.push(context, MaterialPageRoute(builder: (context) => const ChatbotScreen()));
                          },
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  Row(
                    children: [
                      Expanded(
                        child: _buildActionCard(
                          context,
                          title: 'AI Eco\nQuiz',
                          icon: Icons.quiz_rounded,
                          color: AppTheme.surface,
                          iconColor: AppTheme.primary,
                          textColor: AppTheme.onBackground,
                          badge: 'NEW',
                          onTap: () {
                            Navigator.push(context, MaterialPageRoute(builder: (context) => const QuizScreen()));
                          },
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 40),

                  const SectionHeader(
                    title: 'Recent Activity',
                    subtitle: 'Your latest reported complaints',
                  ),
                  const SizedBox(height: 16),
                  
                  // Active Complaints List (Redesigned)
                  complaintState.when(
                    data: (complaints) {
                      if (complaints.isEmpty) {
                        return Container(
                          padding: const EdgeInsets.all(24),
                          decoration: BoxDecoration(
                            color: AppTheme.surface,
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(color: AppTheme.onSurface.withValues(alpha: 0.1)),
                          ),
                          child: const Center(
                            child: Column(
                              children: [
                                Icon(Icons.check_circle_outline_rounded, color: AppTheme.success, size: 48),
                                SizedBox(height: 12),
                                Text(
                                  'No recent complaints.',
                                  style: TextStyle(color: AppTheme.onBackground, fontWeight: FontWeight.w600),
                                ),
                                Text(
                                  'Your area is clean!',
                                  style: TextStyle(color: AppTheme.onSurface, fontSize: 13),
                                ),
                              ],
                            ),
                          ),
                        );
                      }

                      final recentList = complaints.take(3).toList();

                      return ListView.separated(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: recentList.length,
                        separatorBuilder: (ctx, i) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final complaint = recentList[index];
                          return Container(
                            decoration: BoxDecoration(
                              color: AppTheme.surface,
                              borderRadius: BorderRadius.circular(16),
                              boxShadow: [
                                BoxShadow(
                                  color: Colors.black.withValues(alpha: 0.03),
                                  blurRadius: 10,
                                  offset: const Offset(0, 4),
                                )
                              ],
                              border: Border.all(color: AppTheme.onSurface.withValues(alpha: 0.05)),
                            ),
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                borderRadius: BorderRadius.circular(16),
                                onTap: () {
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (context) => ComplaintDetailsScreen(complaint: complaint),
                                    ),
                                  );
                                },
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Row(
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(12),
                                        child: Image.network(
                                          complaint.imageUrl,
                                          width: 72,
                                          height: 72,
                                          fit: BoxFit.cover,
                                          errorBuilder: (context, error, stackTrace) => Container(
                                            width: 72,
                                            height: 72,
                                            color: AppTheme.surfaceVariant,
                                            child: Icon(
                                              Icons.image_rounded,
                                              color: AppTheme.onSurface.withValues(alpha: 0.5),
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 16),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              complaint.category,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 15,
                                                color: AppTheme.onBackground,
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              complaint.description,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                color: AppTheme.onSurface.withValues(alpha: 0.8),
                                                fontSize: 13,
                                              ),
                                            ),
                                            const SizedBox(height: 8),
                                            StatusBadge(text: complaint.status),
                                          ],
                                        ),
                                      ),
                                      const Icon(
                                        Icons.chevron_right_rounded,
                                        color: AppTheme.onSurface,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          );
                        },
                      );
                    },
                    loading: () => const Center(
                      child: Padding(
                        padding: EdgeInsets.all(32.0),
                        child: CircularProgressIndicator(),
                      ),
                    ),
                    error: (err, _) => Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppTheme.error.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Center(
                        child: Text(
                          'Failed to load complaints: $err',
                          style: const TextStyle(color: AppTheme.error, fontSize: 13),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionCard(
    BuildContext context, {
    required String title,
    required IconData icon,
    required Color color,
    required Color iconColor,
    required Color textColor,
    required VoidCallback onTap,
    String? badge,
  }) {
    final isPrimary = color == AppTheme.primary;
    
    return Container(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(20),
        boxShadow: isPrimary
            ? [
                BoxShadow(
                  color: AppTheme.primary.withValues(alpha: 0.25),
                  blurRadius: 15,
                  offset: const Offset(0, 8),
                )
              ]
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                )
              ],
        border: isPrimary ? null : Border.all(color: AppTheme.onSurface.withValues(alpha: 0.1)),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: isPrimary
                            ? Colors.white.withValues(alpha: 0.2)
                            : iconColor.withValues(alpha: 0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(icon, color: iconColor, size: 24),
                    ),
                    if (badge != null)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: isPrimary ? Colors.white.withValues(alpha: 0.2) : AppTheme.surfaceVariant,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          badge,
                          style: TextStyle(
                            color: isPrimary ? Colors.white : AppTheme.onBackground,
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 0.5,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 24),
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        color: textColor,
                        fontWeight: FontWeight.w700,
                        height: 1.2,
                        letterSpacing: -0.3,
                      ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
