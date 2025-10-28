import 'dart:io';
import 'dart:math';

enum CellState { empty, ship, hit, miss }

enum Orientation { horizontal, vertical }

class Point2D {
  final int row; // 0..9
  final int col; // 0..9
  const Point2D(this.row, this.col);
}

class Ship {
  final int size;
  final List<Point2D> cells;
  final Set<String> hits = {};

  Ship(this.size, this.cells);

  bool get isSunk => hits.length >= size;

  bool contains(Point2D p) => cells.any((c) => c.row == p.row && c.col == p.col);

  void registerHit(Point2D p) {
    hits.add('${p.row}:${p.col}');
  }
}

class Board {
  static const int size = 10;
  final List<List<CellState>> grid =
      List.generate(size, (_) => List.generate(size, (_) => CellState.empty));
  final List<Ship> ships = [];

  bool inBounds(Point2D p) => p.row >= 0 && p.row < size && p.col >= 0 && p.col < size;

  bool canPlaceShip(Point2D start, Orientation orientation, int shipSize) {
    final endRow = orientation == Orientation.horizontal ? start.row : start.row + shipSize - 1;
    final endCol = orientation == Orientation.horizontal ? start.col + shipSize - 1 : start.col;
    if (endRow >= size || endCol >= size) return false;

    final cells = <Point2D>[];
    for (int i = 0; i < shipSize; i++) {
      final r = orientation == Orientation.horizontal ? start.row : start.row + i;
      final c = orientation == Orientation.horizontal ? start.col + i : start.col;
      final p = Point2D(r, c);
      if (grid[r][c] != CellState.empty) return false;
      cells.add(p);
    }

    for (final p in cells) {
      for (int dr = -1; dr <= 1; dr++) {
        for (int dc = -1; dc <= 1; dc++) {
          final rr = p.row + dr;
          final cc = p.col + dc;
          if (rr < 0 || rr >= size || cc < 0 || cc >= size) continue;
          if (grid[rr][cc] == CellState.ship) return false;
        }
      }
    }

    return true;
  }

  bool placeShip(Point2D start, Orientation orientation, int shipSize) {
    if (!canPlaceShip(start, orientation, shipSize)) return false;
    final cells = <Point2D>[];
    for (int i = 0; i < shipSize; i++) {
      final r = orientation == Orientation.horizontal ? start.row : start.row + i;
      final c = orientation == Orientation.horizontal ? start.col + i : start.col;
      grid[r][c] = CellState.ship;
      cells.add(Point2D(r, c));
    }
    ships.add(Ship(shipSize, cells));
    return true;
  }

  ({bool hit, bool sunk, Ship? ship}) receiveShot(Point2D p) {
    if (!inBounds(p)) {
      return (hit: false, sunk: false, ship: null);
    }
    final state = grid[p.row][p.col];
    if (state == CellState.hit || state == CellState.miss) {
      return (hit: false, sunk: false, ship: null); // уже стреляли
    }
    if (state == CellState.ship) {
      grid[p.row][p.col] = CellState.hit;
      final ship = ships.firstWhere((s) => s.contains(p));
      ship.registerHit(p);
      final sunk = ship.isSunk;
      return (hit: true, sunk: sunk, ship: ship);
    } else {
      grid[p.row][p.col] = CellState.miss;
      return (hit: false, sunk: false, ship: null);
    }
  }

  bool get allSunk => ships.isNotEmpty && ships.every((s) => s.isSunk);
}

class PlayerStats {
  int shots = 0;
  int hits = 0;
  int misses = 0;
  int sunkShips = 0;

  int get score => hits * 10 + sunkShips * 50 - max(0, shots - hits) * 1;
}

class Player {
  final String name;
  final Board ownBoard = Board();
  final Board fogOfWar = Board(); 
  final PlayerStats stats = PlayerStats();
  final bool isAI;
  final Set<String> usedShots = {};

  Player(this.name, {this.isAI = false}) {
    fogOfWar.ships.clear();
  }

  Point2D aiChooseShot() {
    final rnd = Random();
    while (true) {
      final r = rnd.nextInt(Board.size);
      final c = rnd.nextInt(Board.size);
      final key = '$r:$c';
      if (!usedShots.contains(key)) {
        usedShots.add(key);
        return Point2D(r, c);
      }
    }
  }
}

class Game {
  final Player human;
  final Player ai;
  final List<int> fleet = const [4, 3, 3, 2, 2, 2, 1, 1, 1, 1];
  final bool interactive;

  Game(this.human, this.ai, {this.interactive = true});

  void start() {
    stdout.writeln('Добро пожаловать в Морской Бой!');
    stdout.writeln('Размер поля: 10x10. Корабли: 4; 3,3; 2,2,2; 1,1,1,1.');
    _placeShipsPhase();
    _gameLoop();
    _showResults();
  }

  void _placeShipsPhase() {
    stdout.writeln('\nРАССТАНОВКА КОРАБЛЕЙ');
    _placeShipsForHuman();
    _placeShipsForAI();
  }

  void _placeShipsForHuman() {
    if (!interactive) {
      _autoPlace(human.ownBoard, Random());
      return;
    }
    stdout.writeln('Можете ввести "auto" для автоматической расстановки.');
    while (true) {
      stdout.write('> Выберите режим (auto/manual): ');
      String? input;
      try {
        input = stdin.readLineSync()?.trim().toLowerCase();
      } catch (_) {
        input = 'auto';
      }
      if (input == 'auto') {
        _autoPlace(human.ownBoard, Random());
        _renderOwnBoard(human);
        break;
      } else if (input == 'manual' || input == 'm' || input == '') {
        for (final shipSize in fleet) {
          _renderOwnBoard(human);
          stdout.writeln('Установите корабль размером $shipSize клеток.');
          while (true) {
            stdout.write('Введите координату начала (например, A1) и ориентацию (H/V), через пробел: ');
            String? line;
            try {
              line = stdin.readLineSync();
            } catch (_) {
              line = null;
            }
            if (line == null) continue;
            final parts = line.trim().split(RegExp(r'\s+'));
            if (parts.isEmpty) continue;
            if (parts.length < 2) {
              stdout.writeln('Ошибка: требуется координата и ориентация.');
              continue;
            }
            final coordStr = parts[0];
            final oriStr = parts[1].toUpperCase();
            final p = parseCoord(coordStr);
            if (p == null) {
              stdout.writeln('Неверная координата. Пример: A1 или J10.');
              continue;
            }
            final orientation = (oriStr == 'H') ? Orientation.horizontal : (oriStr == 'V') ? Orientation.vertical : null;
            if (orientation == null) {
              stdout.writeln('Неверная ориентация. Используйте H (гориз.) или V (верт.).');
              continue;
            }
            final ok = human.ownBoard.placeShip(p, orientation, shipSize);
            if (!ok) {
              stdout.writeln('Нельзя разместить корабль здесь. Попробуйте другую позицию/ориентацию.');
            } else {
              _renderOwnBoard(human);
              break;
            }
          }
        }
        break;
      } else {
        stdout.writeln('Неверный ввод. Введите "auto" или "manual".');
      }
    }
  }

  void _placeShipsForAI() {
    _autoPlace(ai.ownBoard, Random());
  }

  void _autoPlace(Board board, Random rnd) {
    for (final shipSize in fleet) {
      bool placed = false;
      int attempts = 0;
      while (!placed) {
        if (attempts++ > 5000) {
          // fallback: очистка и попытка заново
          for (int r = 0; r < Board.size; r++) {
            for (int c = 0; c < Board.size; c++) {
              board.grid[r][c] = CellState.empty;
            }
          }
          board.ships.clear();
          attempts = 0;
        }
        final orientation = rnd.nextBool() ? Orientation.horizontal : Orientation.vertical;
        final row = rnd.nextInt(Board.size);
        final col = rnd.nextInt(Board.size);
        if (board.placeShip(Point2D(row, col), orientation, shipSize)) {
          placed = true;
        }
      }
    }
  }

  void _gameLoop() {
    stdout.writeln('\nИГРА НАЧАЛАСЬ!');
    Player current = human;
    Player opponent = ai;
    while (true) {
      _renderBoards(human: human, ai: ai);
      if (current.isAI || !interactive) {
        // Ход ИИ
        final shot = current.aiChooseShot();
        final result = opponent.ownBoard.receiveShot(shot);
        current.stats.shots++;
        if (result.hit) {
          current.stats.hits++;
          if (result.sunk) current.stats.sunkShips++;
          // отметить в тумане войны
          human.isAI == false && current == human ? null : null; // заглушка для читаемости
        } else {
          current.stats.misses++;
        }
        _updateFog(current, opponent, shot, result.hit);
        stdout.writeln('${current.name} стреляет по ${formatCoord(shot)}: ${result.hit ? (result.sunk ? 'попал и потопил!' : 'попал!') : 'мимо.'}');
        if (opponent.ownBoard.allSunk) {
          stdout.writeln('\nВсе корабли ${opponent.name} потоплены!');
          break;
        }
        // смена хода: при попадании в классике ход сохраняется; оставим попросту смену хода всегда
        final tmp = current; current = opponent; opponent = tmp;
      } else {
        // Ход игрока
        stdout.writeln('Ваш ход. Введите координату выстрела (например, B7).');
        while (true) {
          stdout.write('> ');
          final line = stdin.readLineSync();
          if (line == null) continue;
          final p = parseCoord(line.trim());
          if (p == null) {
            stdout.writeln('Неверный формат. Пример: A1 или J10.');
            continue;
          }
          final key = '${p.row}:${p.col}';
          if (human.usedShots.contains(key)) {
            stdout.writeln('Вы уже стреляли в эту клетку.');
            continue;
          }
          human.usedShots.add(key);
          final result = opponent.ownBoard.receiveShot(p);
          human.stats.shots++;
          if (result.hit) {
            human.stats.hits++;
            if (result.sunk) human.stats.sunkShips++;
          } else {
            human.stats.misses++;
          }
          _updateFog(human, opponent, p, result.hit);
          stdout.writeln(result.hit ? (result.sunk ? 'Попадание и корабль потоплен!' : 'Попадание!') : 'Мимо.');
          break;
        }
        if (opponent.ownBoard.allSunk) {
          stdout.writeln('\nВсе корабли ${opponent.name} потоплены!');
          break;
        }
        // смена хода
        final tmp = current; current = opponent; opponent = tmp;
      }
    }
  }

  void _updateFog(Player attacker, Player defender, Point2D p, bool hit) {
    attacker.fogOfWar.grid[p.row][p.col] = hit ? CellState.hit : CellState.miss;
  }

  void _renderOwnBoard(Player p) {
    stdout.writeln('\nВаше поле:');
    stdout.writeln(_renderBoard(p.ownBoard, revealShips: true));
  }

  void _renderBoards({required Player human, required Player ai}) {
    final left = _renderBoard(human.ownBoard, revealShips: true).split('\n');
    final right = _renderBoard(human.fogOfWar, revealShips: false).split('\n');
    stdout.writeln('\nЛЕВО: Ваше поле                 ПРАВО: Поле противника (туман войны)');
    for (int i = 0; i < max(left.length, right.length); i++) {
      final l = i < left.length ? left[i] : '';
      final r = i < right.length ? right[i] : '';
      stdout.writeln(l.padRight(34) + '   ' + r);
    }
  }

  String _renderBoard(Board board, {required bool revealShips}) {
    final buf = StringBuffer();
    buf.write('   A B C D E F G H I J\n');
    for (int r = 0; r < Board.size; r++) {
      final rowLabel = (r + 1).toString().padLeft(2, ' ');
      buf.write('$rowLabel ');
      for (int c = 0; c < Board.size; c++) {
        final cell = board.grid[r][c];
        String ch;
        switch (cell) {
          case CellState.empty:
            ch = '.';
            break;
          case CellState.ship:
            ch = revealShips ? '■' : '.';
            break;
          case CellState.hit:
            ch = 'X';
            break;
          case CellState.miss:
            ch = 'o';
            break;
        }
        buf.write('$ch ');
      }
      buf.write('\n');
    }
    return buf.toString();
  }

  void _showResults() {
    _renderBoards(human: human, ai: ai);
    stdout.writeln('\nИТОГИ ИГРЫ:');
    void printStats(Player p) {
      stdout.writeln('${p.name}: выстрелов=${p.stats.shots}, попаданий=${p.stats.hits}, промахов=${p.stats.misses}, потоплено=${p.stats.sunkShips}, очки=${p.stats.score}');
    }
    printStats(human);
    printStats(ai);

    if (ai.ownBoard.allSunk && !human.ownBoard.allSunk) {
      stdout.writeln('Победил игрок ${human.name}!');
    } else if (human.ownBoard.allSunk && !ai.ownBoard.allSunk) {
      stdout.writeln('Победил ${ai.name}!');
    } else {
      stdout.writeln('Ничья (оба флота уничтожены одновременно).');
    }
  }
}

Point2D? parseCoord(String input) {
  final s = input.trim().toUpperCase();
  if (s.isEmpty) return null;
  final match = RegExp(r'^(?:([A-J])(\d{1,2})|(\d{1,2})([A-J]))$').firstMatch(s);
  if (match == null) return null;
  String? colChar;
  String? rowNum;
  if (match.group(1) != null) {
    colChar = match.group(1);
    rowNum = match.group(2);
  } else {
    rowNum = match.group(3);
    colChar = match.group(4);
  }
  if (colChar == null || rowNum == null) return null;
  final col = colChar.codeUnitAt(0) - 'A'.codeUnitAt(0);
  final row = int.tryParse(rowNum) ?? -1;
  if (row < 1 || row > 10) return null;
  return Point2D(row - 1, col);
}

String formatCoord(Point2D p) {
  final colChar = String.fromCharCode('A'.codeUnitAt(0) + p.col);
  final rowNum = p.row + 1;
  return '$colChar$rowNum';
}

void runGame() {
  final human = Player('Игрок');
  final ai = Player('ИИ', isAI: true);
  final game = Game(human, ai);
  game.start();
}

void runGameWithMode({required bool interactive}) {
  final human = Player('Игрок');
  final ai = Player('ИИ', isAI: true);
  final game = Game(human, ai, interactive: interactive);
  game.start();
}
