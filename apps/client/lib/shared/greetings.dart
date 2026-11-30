import 'dart:math';

class GreetingPicker {
  const GreetingPicker();

  static const _phrases = [
    [
      'Boa madrugada, {name}. Boa hora para mais um capítulo.',
      'Boa madrugada, {name}. A estante está por aqui.',
      'Boa madrugada, {name}. Que história te trouxe até aqui?',
      'Boa madrugada, {name}. Um bom livro faz companhia.',
      'Boa madrugada, {name}. Continue de onde parou.',
    ],
    [
      'Bom dia, {name}. Qual é a leitura de hoje?',
      'Bom dia, {name}. Sua estante está pronta.',
      'Bom dia, {name}. Um capítulo para começar?',
      'Bom dia, {name}. Abra espaço para uma nova história.',
      'Bom dia, {name}. Um ótimo dia de leitura.',
    ],
    [
      'Boa tarde, {name}. Que tal uma pausa para ler?',
      'Boa tarde, {name}. Sua próxima leitura espera na estante.',
      'Boa tarde, {name}. Hoje cabe mais uma história.',
      'Boa tarde, {name}. Quer retomar o último capítulo?',
      'Boa tarde, {name}. Bom reencontro com seu acervo.',
    ],
    [
      'Boa noite, {name}. Feche o dia com uma boa história.',
      'Boa noite, {name}. Qual capítulo ficou para hoje?',
      'Boa noite, {name}. A estante está aberta.',
      'Boa noite, {name}. Uma boa leitura antes de descansar?',
      'Boa noite, {name}. Volte à história que ficou na cabeça.',
    ],
  ];

  String pick(
    DateTime localTime, {
    required String? previous,
    required Random random,
  }) {
    final period = switch (localTime.hour) {
      < 6 => 0,
      < 12 => 1,
      < 18 => 2,
      _ => 3,
    };
    final choices = _phrases[period]
        .where((phrase) => phrase != previous)
        .toList();
    return choices[random.nextInt(choices.length)];
  }
}
