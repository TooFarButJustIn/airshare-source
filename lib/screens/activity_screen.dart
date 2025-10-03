import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:google_fonts/google_fonts.dart';

class ActivityScreen extends StatelessWidget {
  const ActivityScreen({Key? key}) : super(key: key);

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    return Scaffold(
      backgroundColor: isDark ? Colors.black : const Color(0xFFF2F2F7),
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 100,
            floating: false,
            pinned: true,
            backgroundColor: Colors.transparent,
            elevation: 0,
            flexibleSpace: FlexibleSpaceBar(
              title: Text(
                'Recent Activity',
                style: GoogleFonts.poppins(
                  fontWeight: FontWeight.w600,
                  color: isDark ? Colors.white : Colors.black,
                ),
              ),
              centerTitle: false,
              titlePadding: const EdgeInsets.only(left: 20, bottom: 16),
            ),
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _buildActivitySection(context, 'Today', _getTodayActivities()),
                  const SizedBox(height: 20),
                  _buildActivitySection(context, 'Yesterday', _getYesterdayActivities()),
                  const SizedBox(height: 20),
                  _buildActivitySection(context, 'This Week', _getWeekActivities()),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActivitySection(BuildContext context, String title, List<ActivityItem> activities) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    if (activities.isEmpty) return const SizedBox.shrink();
    
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 16, bottom: 8),
          child: Text(
            title.toUpperCase(),
            style: GoogleFonts.poppins(
              fontSize: 13,
              fontWeight: FontWeight.w500,
              color: isDark 
                  ? Colors.white.withOpacity(0.6)
                  : Colors.black.withOpacity(0.6),
            ),
          ),
        ),
        Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF1C1C1E) : Colors.white,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Column(
            children: activities.map((activity) => _buildActivityTile(context, activity)).toList(),
          ),
        ),
      ],
    );
  }

  Widget _buildActivityTile(BuildContext context, ActivityItem activity) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    
    return ListTile(
      leading: Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(
          color: activity.color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Icon(
          activity.icon,
          size: 20,
          color: activity.color,
        ),
      ),
      title: Text(
        activity.title,
        style: GoogleFonts.poppins(
          fontSize: 16,
          fontWeight: FontWeight.w500,
          color: isDark ? Colors.white : Colors.black,
        ),
      ),
      subtitle: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            activity.description,
            style: GoogleFonts.poppins(
              fontSize: 14,
              color: isDark 
                  ? Colors.white.withOpacity(0.6)
                  : Colors.black.withOpacity(0.6),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            activity.time,
            style: GoogleFonts.poppins(
              fontSize: 12,
              color: isDark 
                  ? Colors.white.withOpacity(0.4)
                  : Colors.black.withOpacity(0.4),
            ),
          ),
        ],
      ),
      trailing: activity.status != null
          ? Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: activity.statusColor?.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                activity.status!,
                style: GoogleFonts.poppins(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: activity.statusColor,
                ),
              ),
            )
          : null,
    );
  }

  List<ActivityItem> _getTodayActivities() {
    return [
      ActivityItem(
        icon: CupertinoIcons.arrow_up_circle_fill,
        title: 'Photo.jpg sent',
        description: 'Sent to MacBook Pro',
        time: '2:30 PM',
        color: Colors.green,
        status: 'Completed',
        statusColor: Colors.green,
      ),
      ActivityItem(
        icon: CupertinoIcons.arrow_down_circle_fill,
        title: 'Document.pdf received',
        description: 'From iPhone 15',
        time: '1:15 PM',
        color: Colors.blue,
        status: 'Completed',
        statusColor: Colors.green,
      ),
      ActivityItem(
        icon: CupertinoIcons.xmark_circle_fill,
        title: 'Video.mp4 failed',
        description: 'Connection lost',
        time: '12:45 PM',
        color: Colors.red,
        status: 'Failed',
        statusColor: Colors.red,
      ),
    ];
  }

  List<ActivityItem> _getYesterdayActivities() {
    return [
      ActivityItem(
        icon: CupertinoIcons.arrow_up_circle_fill,
        title: 'Music.mp3 sent',
        description: 'Sent to Android Device',
        time: '6:20 PM',
        color: Colors.green,
        status: 'Completed',
        statusColor: Colors.green,
      ),
      ActivityItem(
        icon: CupertinoIcons.arrow_down_circle_fill,
        title: 'Archive.zip received',
        description: 'From Windows PC',
        time: '3:10 PM',
        color: Colors.blue,
        status: 'Completed',
        statusColor: Colors.green,
      ),
    ];
  }

  List<ActivityItem> _getWeekActivities() {
    return [
      ActivityItem(
        icon: CupertinoIcons.arrow_up_circle_fill,
        title: 'Presentation.pptx sent',
        description: 'Sent to iPad',
        time: 'Monday 4:30 PM',
        color: Colors.green,
        status: 'Completed',
        statusColor: Colors.green,
      ),
      ActivityItem(
        icon: CupertinoIcons.arrow_down_circle_fill,
        title: 'Images folder received',
        description: 'From MacBook Air',
        time: 'Sunday 2:15 PM',
        color: Colors.blue,
        status: 'Completed',
        statusColor: Colors.green,
      ),
    ];
  }
}

class ActivityItem {
  final IconData icon;
  final String title;
  final String description;
  final String time;
  final Color color;
  final String? status;
  final Color? statusColor;

  ActivityItem({
    required this.icon,
    required this.title,
    required this.description,
    required this.time,
    required this.color,
    this.status,
    this.statusColor,
  });
}
