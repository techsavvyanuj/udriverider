import 'package:hive/hive.dart';

late final Box box;
late final Box lanBox;

void initializeBoxes() {
  box = Hive.box('appBox');
  lanBox = Hive.box('lanBox');
}

class UserData {
  saveLoginData(String key, String value) {
    box.put(key, value);
  }
}
