import 'package:flutter/material.dart';
import 'challenges_screen.dart';
import 'friends_screen.dart';
import 'profile_screen.dart';
import 'stats_screen.dart';
import 'timer_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key});

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      const TimerScreen(),
      const ChallengesScreen(),
      const FriendsScreen(),
      const StatsScreen(),
      const ProfileScreen(),
    ];

    return Scaffold(
      body: pages[_index],
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(
              icon: Icon(Icons.timer_outlined), label: 'Timer'),
          NavigationDestination(
              icon: Icon(Icons.emoji_events_outlined), label: 'Challenges'),
          NavigationDestination(
              icon: Icon(Icons.groups_outlined), label: 'Communauté'),
          NavigationDestination(icon: Icon(Icons.bar_chart), label: 'Stats'),
          NavigationDestination(
              icon: Icon(Icons.person_outline), label: 'Profil'),
        ],
      ),
    );
  }
}