import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:go_router/go_router.dart';

class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("Home"),
        actions: [
          IconButton(
            icon: const Icon(Icons.swap_horiz),
            tooltip: 'Transactions',
            onPressed: () => context.push('/transactions'),
          ),
          IconButton(
            icon: const Icon(Icons.account_balance),
            tooltip: 'Accounts',
            onPressed: () => context.push('/account'),
          ),
          IconButton(
            icon: const Icon(Icons.chat),
            onPressed: () => context.push('/chat'),
          ),
          IconButton(
            icon: const Icon(Icons.table_chart),
            tooltip: 'Metadata',
            onPressed: () => context.push('/metadata'),
          ),
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: 'Settings',
            onPressed: () => context.push('/settings'),
          ),
          IconButton(
            icon: const Icon(Icons.logout),
            tooltip: 'Logout',
            onPressed: () async {
              await FirebaseAuth.instance.signOut();
              context.go('/');
            },
          ),
        ],
      ),
      body: const Center(child: Text("Welcome to AI Replica App")),
    );
  }
}
