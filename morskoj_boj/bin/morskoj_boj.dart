import 'package:morskoj_boj/morskoj_boj.dart';

void main(List<String> arguments) {
  final nonInteractive = arguments.contains('--auto');
  runGameWithMode(interactive: !nonInteractive);
}
