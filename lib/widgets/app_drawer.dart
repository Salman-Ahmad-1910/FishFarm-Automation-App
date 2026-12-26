import 'package:flutter/material.dart';

import '../screens/customers_screen.dart';
import '../screens/limits_screen.dart';
import '../screens/sales_screen.dart';
import '../screens/sell_fish_screen.dart';
import 'common_ui.dart';

/// The 3-line menu of the home page.
class AppDrawer extends StatelessWidget {
  /// Called after a page opened from the menu is closed.
  final VoidCallback onClosed;

  const AppDrawer({super.key, required this.onClosed});

  @override
  Widget build(BuildContext context) {
    Widget item(IconData icon, String title, Widget Function() page) {
      return ListTile(
        leading: Icon(icon),
        title: Text(title),
        onTap: () async {
          final navigator = Navigator.of(context);
          Scaffold.of(context).closeDrawer();
          await navigator.push(MaterialPageRoute<void>(builder: (_) => page()));
          onClosed();
        },
      );
    }

    return Drawer(
      backgroundColor: AppColors.card,
      child: SafeArea(
        child: ListView(
          children: [
            const ListTile(
              title: Text(
                'Fish Farm',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
              ),
            ),
            item(Icons.sell_rounded, 'Sell Fish', () => const SellFishScreen()),
            item(
              Icons.people_rounded,
              'Customers & Credit',
              () => const CustomersScreen(),
            ),
            item(
              Icons.receipt_long_rounded,
              'Sales History',
              () => const SalesScreen(),
            ),
            item(Icons.tune_rounded, 'Limits', () => const LimitsScreen()),
          ],
        ),
      ),
    );
  }
}
