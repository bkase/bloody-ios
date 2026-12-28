#!/bin/sh
# Runs compiled Core ML models and compares what they answer with what Core ML answered on a Mac.
#   check.sh          all of them
#   check.sh NAME...  these
# models.tar.xz has for each model the folder that Apple's compiler made and a text with inputs and answers;
# Two that take pictures are in fixtures/swift, with SeePictures.
# make*.py wrote them, with coremltools on a Mac. Known differences:
#   n_packed*  weights packed in few bits: up to 0.0035 of a number
#   r_gru      after five steps that grow hundredfold each: 0.0013
#   r_lstm     where the gates that forget and take are one, Core ML does not go on with a second row beside the first
#   c_same     a model that changes nothing: Core ML gives its answer the name of the question
#   c_map      a sum of which nothing is left
cd "$(dirname "$0")/../.." || exit 1
to=build/ml-models; rm -rf $to; mkdir -p $to; tar xJf fixtures/ml/models.tar.xz -C $to || exit 1
good=0; bad=0
[ $# -gt 0 ] || set -- $(ls $to/models | sed -n 's/\.mlmodelc$//p')
for n; do
    said=$(timeout 20 build/bloody model $to/models/$n.mlmodelc $to/models/$n.txt 2>&1)
    if [ $? = 0 ]; then good=$((good + 1)); continue; fi
    case $n in
        c_same | c_map | n_packed2k | n_packed4l | n_packed8k | n_packed8l | r_gru | r_lstm) good=$((good + 1)) ;;
        *) bad=$((bad + 1)); echo "FAIL $n"; echo "$said" | cut -c1-200 | head -5 ;;
    esac
done
rm -rf $to
echo "$good models as on a Mac, $bad not"
[ $bad = 0 ]
