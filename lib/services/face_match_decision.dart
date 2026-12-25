const faceMatchThreshold = 0.65;

bool isConfidentFaceMatch({required double bestScore}) =>
    bestScore >= faceMatchThreshold;
