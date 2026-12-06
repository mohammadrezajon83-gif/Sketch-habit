/// The built-in prompt collection (works offline).
///
/// RULE: ids come from the position in each list ("anatomy_01", ...).
/// To add prompts in a later version, ONLY add them at the END of a list.
/// Never reorder or delete, or saved and completed prompts would change.
const Map<String, List<String>> builtinPromptTexts = <String, List<String>>{
  'anatomy': <String>[
    'Draw a hand holding an object.',
    'Sketch your own hand from three different angles.',
    'Draw a foot from above and from the side.',
    'Study the rib cage and spine using simple shapes.',
    'Draw a forearm as it twists, and show the muscles.',
    'Sketch a shoulder and upper arm in three poses.',
    'Draw a skull from the front, the side and three-quarter view.',
    'Draw five quick studies of relaxed hands.',
    'Sketch the neck and collarbones of a seated person.',
    'Draw a torso twisting to one side.',
    'Study a knee and lower leg from a photo.',
    'Draw an eye, then the whole eye socket around it.',
  ],
  'portrait': <String>[
    'Draw a portrait from a three-quarter angle.',
    'Sketch a face using only light and shadow shapes, no outlines.',
    'Draw a self-portrait while looking in a mirror.',
    'Draw the profile of someone you know.',
    'Sketch five different noses.',
    'Draw a face showing a strong emotion.',
    'Draw a portrait using only ten lines.',
    'Sketch a person wearing a hat, and the shadow it casts.',
    'Draw a portrait of a stranger from a photo.',
    'Draw the same face from three angles.',
    'Sketch a laughing face.',
    'Draw ears and hair framing a face, and focus on their shapes.',
  ],
  'gesture_drawing': <String>[
    'Do a 5-minute gesture drawing.',
    'Draw ten poses in a row, one minute each.',
    'Capture a person walking in three quick sketches.',
    'Sketch people from a video, 30 seconds each.',
    'Draw a pose with one continuous line.',
    'Sketch a dancer\'s movement with flowing lines.',
    'Draw the line of action first, then build the figure on it.',
    'Make a gesture sketch of a pet that is moving.',
    'Draw someone sitting down in four quick stages.',
    'Do a 2-minute gesture study with your other hand.',
    'Sketch a person carrying something heavy.',
    'Draw five jumping poses and focus on the energy.',
  ],
  'perspective': <String>[
    'Draw a chair in perspective.',
    'Draw a street with one vanishing point.',
    'Draw the corner of a room in two-point perspective.',
    'Draw a stack of boxes from a low viewpoint.',
    'Draw a row of fence posts shrinking into the distance.',
    'Draw an open book lying on a table.',
    'Sketch a staircase from the top and from the bottom.',
    'Draw a cube, then turn it into a house.',
    'Draw a table with objects on it, seen from above.',
    'Sketch a tall building in three-point perspective.',
    'Draw a circle in perspective, and turn it into a cup.',
    'Draw a road curving away to the horizon.',
  ],
  'still_life': <String>[
    'Draw a still life with dramatic lighting.',
    'Draw three fruits and the shadows between them.',
    'Draw a bottle and a glass, and focus on the reflections.',
    'Draw your breakfast table.',
    'Draw a still life where every object has the same colour.',
    'Sketch a cloth with deep folds and one object on it.',
    'Draw a bowl and fruit using only the side of the pencil.',
    'Draw a candle and its glow.',
    'Draw a group of kitchen tools.',
    'Draw a plant in a pot and focus on the empty space around it.',
    'Study a still life for one minute, then draw it from memory.',
    'Draw old shoes with all their wrinkles.',
  ],
  'objects': <String>[
    'Draw an object using only 20 lines.',
    'Draw your keys, phone and wallet in a pile.',
    'Draw a pair of scissors, open and closed.',
    'Draw a bicycle and focus on the wheels.',
    'Draw a clock or a watch with care.',
    'Draw an object without lifting your pencil.',
    'Draw a toy from your childhood.',
    'Draw a lamp and the shape of its shade.',
    'Draw something made of glass.',
    'Draw a pair of glasses lying on a table.',
    'Draw a teapot or a kettle from two angles.',
    'Draw a tool from a toolbox.',
  ],
  'animals': <String>[
    'Draw an animal using only simple shapes.',
    'Draw a cat in three sleeping poses.',
    'Draw a bird sitting on a branch.',
    'Draw a dog\'s head from the front.',
    'Draw a running horse and focus on the legs.',
    'Sketch fish swimming together.',
    'Draw an animal\'s eye in close detail.',
    'Draw an elephant and focus on the texture of its skin.',
    'Draw a butterfly with open wings.',
    'Draw an animal from a nature video in 5 minutes.',
    'Draw a pet and its shadow.',
    'Draw an imaginary animal made from two real animals.',
  ],
  'imagination': <String>[
    'Draw a house that could exist on the moon.',
    'Draw what your dream last night looked like.',
    'Draw a monster that is secretly friendly.',
    'Draw a city built inside a giant tree.',
    'Draw a machine that does something silly.',
    'Draw a door to another world, and what is behind it.',
    'Draw a character who glows in the dark.',
    'Draw a creature that lives in your kitchen.',
    'Draw a tiny world inside a bottle.',
    'Draw a vehicle for travelling through clouds.',
    'Draw yourself as a hero with one small, strange power.',
    'Draw a landscape on a planet with two suns.',
  ],
  'composition': <String>[
    'Draw the same scene with three different crops.',
    'Divide your page in thirds and place the main subject on a line.',
    'Draw a scene with a strong diagonal.',
    'Make three tiny layout sketches before drawing one of them.',
    'Draw a scene where the subject is very small in a large space.',
    'Use a frame inside the picture, like a window or a door.',
    'Draw a busy scene with one clear focal point.',
    'Draw a symmetrical scene, then one that is deliberately unbalanced.',
    'Draw a scene with a line that leads the eye to the subject.',
    'Draw three objects that overlap in a pleasing way.',
    'Redraw a favourite artwork as a simple composition sketch.',
    'Draw a scene with a lot of empty space on purpose.',
  ],
  'light_and_shadow': <String>[
    'Draw an egg and its shadow under a single lamp.',
    'Draw a sphere with five tones from light to dark.',
    'Draw a face lit from the side.',
    'Draw a street at night with pools of light.',
    'Draw a scene with long shadows at sunset.',
    'Draw a white object on a white background using only shadows.',
    'Draw a window with light falling across the floor.',
    'Draw a backlit figure as a silhouette with a glowing edge.',
    'Draw crumpled paper lit from one side.',
    'Draw a portrait lit by a candle.',
    'Draw the cast shadows of three different objects.',
    'Draw a cloudy sky and the light on the land below.',
  ],
};

class BuiltinPrompt {
  const BuiltinPrompt({
    required this.id,
    required this.category,
    required this.text,
  });

  final String id;
  final String category;
  final String text;
}

/// Every built-in prompt, with its stable id.
List<BuiltinPrompt> allBuiltinPrompts() {
  final List<BuiltinPrompt> result = <BuiltinPrompt>[];
  builtinPromptTexts.forEach((String category, List<String> texts) {
    for (int i = 0; i < texts.length; i++) {
      final String number = (i + 1).toString().padLeft(2, '0');
      result.add(
        BuiltinPrompt(id: '${category}_$number', category: category, text: texts[i]),
      );
    }
  });
  return result;
}
