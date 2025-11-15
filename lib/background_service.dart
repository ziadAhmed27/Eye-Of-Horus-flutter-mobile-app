import 'package:background_fetch/background_fetch.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:just_audio/just_audio.dart';

@pragma('vm:entry-point')
void backgroundFetchHeadlessTask(HeadlessTask task) async {
  // Initialize flutter_local_notifications for the headless task
  final FlutterLocalNotificationsPlugin flutterLocalNotificationsPlugin =
      FlutterLocalNotificationsPlugin();

  const AndroidInitializationSettings initializationSettingsAndroid =
      AndroidInitializationSettings('app_icon');

  const InitializationSettings initializationSettings = InitializationSettings(
    android: initializationSettingsAndroid,
  );
  await flutterLocalNotificationsPlugin.initialize(initializationSettings);

  print(
      '[BackgroundFetch] Headless event received: ${task.taskId} at ${DateTime.now()}');

  const AndroidNotificationDetails androidPlatformChannelSpecifics =
      AndroidNotificationDetails(
    'background_fetch_channel',
    'Background Fetch Notifications',
    channelDescription: 'Notifications from background fetch tasks',
    importance: Importance.max,
    priority: Priority.high,
    showWhen: false,
  );
  const NotificationDetails platformChannelSpecifics =
      NotificationDetails(android: androidPlatformChannelSpecifics);

  await flutterLocalNotificationsPlugin.show(
    0, // Notification ID
    'Background Task Executed', // Title
    'Task ${task.taskId} ran at ${DateTime.now().toLocal()}', // Body
    platformChannelSpecifics,
    payload: 'item x',
  );

  // Play music in the background
  final player = AudioPlayer();
  try {
    await player.setUrl(
        'https://www.soundhelix.com/examples/mp3/SoundHelix-Song-1.mp3'); // Example audio URL
    await player.play();
    print('[BackgroundFetch] Music started');
  } catch (e) {
    print('[BackgroundFetch] Error playing music: $e');
  }

  BackgroundFetch.finish(task.taskId);
}
