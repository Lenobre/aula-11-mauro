// main.dart - Calculadora com Memória + SQLite + Histórico (Tudo em 1 arquivo)
import 'package:flutter/material.dart';
import 'package:sqflite/sqflite.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart';
import 'dart:io';

// ========================================
// DATABASE HELPER
// ========================================
class DBHelper {
  static Database? _db;
  static final DBHelper instance = DBHelper._();

  DBHelper._();

  Future<Database> get db async {
    _db ??= await _init();
    return _db!;
  }

  Future<Database> _init() async {
    Directory dir = await getApplicationDocumentsDirectory();
    String path = join(dir.path, 'calc.db');
    return await openDatabase(path, version: 1, onCreate: _create);
  }

  Future _create(Database db, int v) async {
    await db.execute('''
      CREATE TABLE dados (
        id INTEGER PRIMARY KEY,
        tela TEXT,
        memoria REAL
      )
    ''');

    await db.execute('''
      CREATE TABLE operacoes (
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        expressao TEXT,
        resultado REAL,
        timestamp TEXT
      )
    ''');

    await db.insert('dados', {'tela': '0', 'memoria': 0.0});
  }

  // Salvar estado
  Future<void> salvarEstado(String tela, double memoria) async {
    final dbClient = await db;
    await dbClient.delete('dados');
    await dbClient.insert('dados', {'tela': tela, 'memoria': memoria});
  }

  // Carregar estado
  Future<Map<String, dynamic>> carregarEstado() async {
    final dbClient = await db;
    final res = await dbClient.query('dados');
    return res.isNotEmpty ? res.first : {'tela': '0', 'memoria': 0.0};
  }

  // Salvar operação
  Future<void> salvarOperacao(String expr, double res) async {
    final dbClient = await db;
    await dbClient.insert('operacoes', {
      'expressao': expr,
      'resultado': res,
      'timestamp': DateTime.now().toIso8601String(),
    });
  }

  // Listar operações
  Future<List<Map<String, dynamic>>> getOperacoes() async {
    final dbClient = await db;
    return await dbClient.query('operacoes', orderBy: 'timestamp DESC');
  }
}

// ========================================
// CALCULATOR SCREEN
// ========================================
class CalculatorScreen extends StatefulWidget {
  @override
  _CalculatorScreenState createState() => _CalculatorScreenState();
}

class _CalculatorScreenState extends State<CalculatorScreen> {
  String output = "0";
  String _output = "0";
  double num1 = 0.0;
  double num2 = 0.0;
  String operand = "";
  double memory = 0.0;

  final DBHelper db = DBHelper.instance;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final data = await db.carregarEstado();
    setState(() {
      output = data['tela'];
      _output = output;
      memory = data['memoria'];
    });
  }

  Future<void> _save() => db.salvarEstado(output, memory);

  void press(String text) async {
    if (text == "C") {
      _output = "0";
      num1 = num2 = 0.0;
      operand = "";
    } else if (text == "+" || text == "-" || text == "*" || text == "/") {
      num1 = double.parse(output);
      operand = text;
      _output = "0";
    } else if (text == "=") {
      num2 = double.parse(output);
      double result = 0;
      String expr = "$num1 $operand $num2";

      if (operand == "+") result = num1 + num2;
      if (operand == "-") result = num1 - num2;
      if (operand == "*") result = num1 * num2;
      if (operand == "/" && num2 != 0) result = num1 / num2;
      if (operand == "/" && num2 == 0) _output = "Erro";

      if (_output != "Erro") {
        _output = result.toString();
        await db.salvarOperacao(expr, result);
      }

      operand = "";
      num1 = result;
    } else if (text == ".") {
      if (_output.contains(".")) return;
      _output += ".";
    } else if (text == "MC") {
      memory = 0.0;
    } else if (text == "MR") {
      _output = memory.toString();
    } else if (text == "M+") {
      memory += double.parse(output);
    } else if (text == "M-") {
      memory -= double.parse(output);
    } else {
      _output = _output == "0" ? text : _output + text;
    }

    setState(() {
      output = _format(double.tryParse(_output) ?? 0);
    });

    await _save();
  }

  String _format(double? n) {
    if (n == null) return "Erro";
    String s = n.toStringAsFixed(2);
    return s.endsWith(".00") ? s.substring(0, s.length - 3) : s;
  }

  Widget btn(String t, Color c, [Color txt = Colors.white]) {
    return Expanded(
      child: Padding(
        padding: EdgeInsets.all(4),
        child: ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: c,
            foregroundColor: txt,
            padding: EdgeInsets.all(20),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
            ),
          ),
          onPressed: () => press(t),
          child: Text(
            t,
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text("Calculadora com Memória"),
        actions: [
          IconButton(
            icon: Icon(Icons.history),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => HistoryScreen()),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          Container(
            padding: EdgeInsets.all(20),
            alignment: Alignment.centerRight,
            child: Text(
              output,
              style: TextStyle(fontSize: 48, fontWeight: FontWeight.bold),
            ),
          ),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 20),
            alignment: Alignment.centerRight,
            child: Text(
              memory != 0 ? "M: ${memory.toStringAsFixed(2)}" : "",
              style: TextStyle(fontSize: 18, color: Colors.grey[600]),
            ),
          ),
          Divider(),
          Expanded(
            child: Column(
              children: [
                Row(
                  children: [
                    btn("MC", Colors.red),
                    btn("MR", Colors.blue),
                    btn("M+", Colors.blue),
                    btn("M-", Colors.blue),
                  ],
                ),
                Row(
                  children: [
                    btn("7", Colors.grey[800]!),
                    btn("8", Colors.grey[800]!),
                    btn("9", Colors.grey[800]!),
                    btn("/", Colors.orange),
                  ],
                ),
                Row(
                  children: [
                    btn("4", Colors.grey[800]!),
                    btn("5", Colors.grey[800]!),
                    btn("6", Colors.grey[800]!),
                    btn("*", Colors.orange),
                  ],
                ),
                Row(
                  children: [
                    btn("1", Colors.grey[800]!),
                    btn("2", Colors.grey[800]!),
                    btn("3", Colors.grey[800]!),
                    btn("-", Colors.orange),
                  ],
                ),
                Row(
                  children: [
                    btn("C", Colors.red),
                    btn("0", Colors.grey[800]!),
                    btn(".", Colors.grey[800]!),
                    btn("+", Colors.orange),
                  ],
                ),
                Row(children: [btn("=", Colors.green, Colors.white)]),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ========================================
// HISTORY SCREEN
// ========================================
class HistoryScreen extends StatefulWidget {
  @override
  _HistoryScreenState createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  List<Map<String, dynamic>> ops = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final data = await DBHelper.instance.getOperacoes();
    setState(() => ops = data);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text("Histórico")),
      body: ops.isEmpty
          ? Center(child: Text("Nenhuma operação ainda."))
          : ListView.builder(
              itemCount: ops.length,
              itemBuilder: (_, i) {
                final op = ops[i];
                return ListTile(
                  title: Text("${op['expressao']} = ${op['resultado']}"),
                  subtitle: Text(
                    op['timestamp'].split('T').first +
                        " " +
                        op['timestamp'].split('T')[1].split('.').first,
                  ),
                );
              },
            ),
    );
  }
}

// ========================================
// MAIN
// ========================================
void main() {
  runApp(
    MaterialApp(
      title: "Calculadora SQLite",
      home: CalculatorScreen(),
      debugShowCheckedModeBanner: false,
      theme: ThemeData(primarySwatch: Colors.blue, useMaterial3: true),
    ),
  );
}
