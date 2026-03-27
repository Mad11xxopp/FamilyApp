import 'package:flutter/material.dart';
import '../core/constants.dart';
import '../l10n/app_localizations.dart';
import '../widgets/service_scope.dart';
import 'family_calendar_screen.dart';
import 'weekly_routine_screen.dart';
import 'trip_plan_screen.dart';
import 'shopping_list_screen.dart';
import 'tasks_screen.dart';
import 'today_events_screen.dart';

class PlanScreen extends StatelessWidget {
  const PlanScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final roles = ServiceScope.of(context).roles;
    final canEdit = roles.can(Permission.editSchedule);
    final l = AppLocalizations.of(context)!;

    return Scaffold(
      appBar: AppBar(
        title: Text(l.myPlans),
        backgroundColor: Colors.teal,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _planCard(
            context: context,
            title: l.familyCalendar,
            subtitle: l.allFamilyEvents,
            icon: Icons.calendar_today,
            color: Colors.blue,
            screen: const FamilyCalendarScreen(),
          ),
          _planCard(
            context: context,
            title: l.todayEvents,
            subtitle: l.whatsHappeningToday,
            icon: Icons.today,
            color: Colors.teal,
            screen: const TodayEventsScreen(),
          ),
          if (canEdit)
            _planCard(
              context: context,
              title: l.weeklyRoutine,
              subtitle: l.schoolSportSleep,
              icon: Icons.repeat,
              color: Colors.green,
              screen: const WeeklyRoutineScreen(),
            ),
          if (canEdit)
            _planCard(
              context: context,
              title: l.tasks,
              subtitle: l.familyTodoList,
              icon: Icons.check_circle,
              color: Colors.indigo,
              screen: const TasksScreen(),
            ),
          if (canEdit)
            _planCard(
              context: context,
              title: l.tripPlanning,
              subtitle: l.familyTripsVacations,
              icon: Icons.airplanemode_active,
              color: Colors.purple,
              screen: const TripPlanScreen(),
            ),
          if (roles.can(Permission.viewShoppingList))
            _planCard(
              context: context,
              title: l.shoppingList,
              subtitle: l.groceriesAndEssentials,
              icon: Icons.shopping_cart,
              color: Colors.orange,
              screen: const ShoppingListScreen(),
            ),
        ],
      ),
    );
  }

  Widget _planCard({
    required BuildContext context,
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required Widget screen,
  }) {
    return Card(
      elevation: 4,
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: color.withOpacity(0.15),
          child: Icon(icon, color: color),
        ),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(subtitle),
        trailing: const Icon(Icons.arrow_forward_ios, size: 16),
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => screen),
          );
        },
      ),
    );
  }
}
