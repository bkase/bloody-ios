"""A third set of Core ML models: pictures that go into networks, bends of layers that remember, sizes that come as values, loops with ways out.
  python make3.py OUT [NAME...]    as make2.py (which it needs beside it, with make.py). LOCAL=1 only writes OUT/source."""
import os, sys
here = os.path.dirname(os.path.abspath(__file__)); src2 = open(os.path.join(here, 'make2.py')).read()
exec(src2[:src2.index("I4 = real(1, 4, 6, 6)")])
from PIL import Image
I4 = real(1, 4, 6, 6); T3 = real(2, 3, 4); F = np.float32
def picture(w, h, gray=False):
    p = Image.fromarray(np.uint8([[[x * 23 % 256, y * 31 % 256, (x * y * 7) % 256] for x in range(w)] for y in range(h)]))
    return p.convert('L') if gray else p
def seen(name, shape_old, gray=False, mean=False, **more):
    """A network with a picture; the text file has the picture as RGB (or gray) rows."""
    def go():
        c = 1 if gray else 3
        b = NeuralNetworkBuilder([('image', datatypes.Array(c, 6, 8))], [('y', None)], disable_rank5_shape_mapping=not shape_old)
        b.add_convolution('c', c, 2, 3, 3, 1, 1, 'valid', 1, real(3, 3, c, 2) / 50, real(2), True, input_name='image', output_name='y')
        b.set_pre_processing_parameters(image_input_names=['image'], **more)
        t = b.spec.description.input[0].type
        if t.WhichOneof('Type') != 'imageType': t.imageType.width = 8; t.imageType.height = 6
        t.imageType.colorSpace = ct.proto.FeatureTypes_pb2.ImageFeatureType.ColorSpace.Value('GRAYSCALE' if gray else 'BGR' if more.get('is_bgr') else 'RGB')
        if mean:
            del b.nn_spec.preprocessing[:]; q = b.nn_spec.preprocessing.add(); q.featureName = 'image'; q.meanImage.meanImage.extend([float(i % 11) for i in range(c * 48)])
        m = ct.models.MLModel(b.spec, compute_units=ct.ComputeUnit.CPU_ONLY); compile_(m, name)
        p = picture(8, 6, gray); given = {'image': np.asarray(p).astype(F)}; write(name, given, {} if LOCAL else m.predict({'image': p}))
    attempt(name, go)
seen('i_rgb', False, image_scale=1 / 127.5, red_bias=-1., green_bias=-.5, blue_bias=-.25); seen('i_bgr', False, is_bgr=True, image_scale=.02, red_bias=-1., green_bias=-.5, blue_bias=-.25)
seen('i_gray', False, gray=True, image_scale=.01, gray_bias=-.5); seen('i_old', True, image_scale=1 / 255.); seen('i_mean', True, mean=True); seen('i_plain', False)
def echo():
    """Gives the picture back as numbers, to see how Vision cuts and scales."""
    b = NeuralNetworkBuilder([('image', datatypes.Array(3, 6, 8))], [('y', None)], disable_rank5_shape_mapping=True); b.add_activation('l', 'LINEAR', 'image', 'y', [1., 0.]); b.set_pre_processing_parameters(image_input_names=['image'])
    m = ct.models.MLModel(b.spec, compute_units=ct.ComputeUnit.CPU_ONLY); compile_(m, 'i_echo'); p = picture(8, 6); write('i_echo', {'image': np.asarray(p).astype(F)}, {} if LOCAL else m.predict({'image': p}))
attempt('i_echo', echo)
def boxes():
    """What finders of things look like: a network that says boxes and chances, and then only the best of those that lie on each other."""
    at = F([[.3, .3, .2, .4], [.32, .3, .2, .4], [.7, .6, .3, .2], [.1, .9, .1, .1]]); odds = F([[.9, .05], [.8, .1], [.2, .7], [.1, .15]])
    b = NeuralNetworkBuilder([('image', datatypes.Array(3, 6, 8))], [('raw_odds', datatypes.Array(4, 2)), ('raw_at', datatypes.Array(4, 4))], disable_rank5_shape_mapping=True); b.set_pre_processing_parameters(image_input_names=['image'])
    b.add_reduce_sum('s', 'image', 's', reduce_all=True); b.add_elementwise('z', ['s'], 'z', 'MULTIPLY', alpha=0.)
    for n, v in (('raw_odds', odds), ('raw_at', at)): b.add_load_constant_nd(n + 'c', n + 'c', v, list(v.shape)); b.add_add_broadcastable(n, [n + 'c', 'z'], n)
    for f in b.spec.description.output: f.type.multiArrayType.dataType = 65600
    s = ct.proto.Model_pb2.Model(); s.specificationVersion = 4; s.description.input.add().CopyFrom(b.spec.description.input[0]); pipe = s.pipeline; pipe.models.add().CopyFrom(b.spec); n = pipe.models.add(); n.specificationVersion = 4
    for f in b.spec.description.output: n.description.input.add().CopyFrom(f)
    q = n.nonMaximumSuppression; q.confidenceInputFeatureName = 'raw_odds'; q.coordinatesInputFeatureName = 'raw_at'; q.confidenceOutputFeatureName = 'confidence'; q.coordinatesOutputFeatureName = 'coordinates'; q.iouThreshold = .5; q.confidenceThreshold = .3; q.pickTop.perClass = True; q.stringClassLabels.vector.extend(['cat', 'dog'])
    for name, wide in (('confidence', 2), ('coordinates', 4)):
        for d in (n.description, s.description):
            f = d.output.add(); f.name = name; a = f.type.multiArrayType; a.dataType = 65600
            for lo, hi in ((0, -1), (wide, wide)): r = a.shapeRange.sizeRanges.add(); r.lowerBound = lo; r.upperBound = hi
    m = ct.models.MLModel(s, compute_units=ct.ComputeUnit.CPU_ONLY); compile_(m, 'i_boxes'); p = picture(8, 6); write('i_boxes', {'image': np.asarray(p).astype(F)}, {} if LOCAL else m.predict({'image': p}))
attempt('i_boxes', boxes)

S5 = real(5, 2, 3, 1, 1); H = real(1, 2, 4, 1, 1); mem = dict(x=S5, h=H, c=real(1, 2, 4, 1, 1))
BENT = ['RELU', 'TANH', 'SIGMOID', 'LINEAR', 'SIGMOID_HARD', 'SCALED_TANH', 'SOFTSIGN', 'SOFTPLUS', 'ELU', 'LEAKYRELU', 'THRESHOLDEDRELU']
def act(k): return k if k in ('RELU', 'TANH', 'SIGMOID', 'SIGMOID_HARD', 'LINEAR', 'SOFTSIGN', 'SOFTPLUS') else (k, *([1.2, .6] if k == 'SCALED_TANH' else [.3]))
def w4(n, m): return [real(n, m) for _ in range(4)]
def other(b, k):
    a = b.nn_spec.layers[-1].simpleRecurrent.activation; e = {'SCALED_TANH': 'scaledTanh', 'SOFTSIGN': 'softsign', 'SOFTPLUS': 'softplus', 'ELU': 'ELU', 'LEAKYRELU': 'leakyReLU', 'THRESHOLDEDRELU': 'thresholdedReLU'}.get(k)
    if not e: return
    q = getattr(a, e); q.SetInParent()
    for f, v in (('alpha', .7), ('beta', .6)):
        if f in q.DESCRIPTOR.fields_by_name: setattr(q, f, v)
net('r_plain', mem, *[(lambda b, o, k=k: (b.add_simple_rnn(o[0], real(4, 4), real(4, 3), real(4), 4, 3, k if k in BENT[:5] else 'LINEAR', ['x', 'h'], o, output_all=True), other(b, k)), 2) for k in BENT])
net('r_gru', mem, *[(lambda b, o, k=k, q=q: b.add_gru(o[0], [real(4, 4) for _ in range(3)], [real(4, 3) for _ in range(3)], [real(4) for _ in range(3)], 4, 3, ['x', 'h'], o, activation=act(k), inner_activation=act(q), output_all=True), 2) for k, q in (('RELU', 'SIGMOID'), ('SIGMOID', 'TANH'), ('LINEAR', 'RELU'), ('TANH', 'LINEAR'))])
net('r_lstm', mem, *[(lambda b, o, a=a, f=f: b.add_unilstm(o[0], w4(4, 4), w4(4, 3), w4(4, 1), 4, 3, ['x', 'h', 'c'], o, act(a[0]), act(a[1]), act(a[2]), output_all=True, coupled_input_forget_gate=f, cell_clip_threshold=3.), 3) for a, f in ((('SIGMOID', 'TANH', 'TANH'), True), (('SIGMOID_HARD', 'RELU', 'SIGMOID'), False), (('TANH', 'SIGMOID', 'LINEAR'), False), (('RELU', 'SIGMOID_HARD', 'RELU'), False))])

Y3 = real(2, 3, 4); num = lambda *v: F(v)
def cmp(b, o, *l):  # numbers that are 0 or 1
    b.add_greater_than(o + 'p', ['x'], o + 'p', alpha=0.); b.add_greater_than(o + 'q', ['y'], o + 'q', alpha=.3)
net('d_logic', dict(x=T3, y=Y3), *[lambda b, o, k=k: (cmp(b, o), b.add_logical(o, [o + 'p', o + 'q'], o, k)) for k in ('AND', 'OR', 'XOR')], lambda b, o: (cmp(b, o), b.add_logical(o, [o + 'p'], o, 'NOT')),
    lambda b, o: b.add_elementwise(o, ['x', 'y', 'x'], o, 'ADD'), lambda b, o: b.add_elementwise(o, ['x', 'y', 'x'], o, 'MULTIPLY'), lambda b, o: b.add_elementwise(o, ['x', 'y', 'x'], o, 'MAX'), lambda b, o: b.add_elementwise(o, ['x', 'y', 'x'], o, 'MIN'), lambda b, o: b.add_elementwise(o, ['x', 'y', 'x'], o, 'AVE'), lambda b, o: b.add_min_broadcastable(o, ['x', 'y'], o), lambda b, o: b.add_argsort(o, 'x', o, axis=1), lambda b, o: b.add_argmin(o, 'x', o, 0))
net('d_sizes', dict(x=T3, s=num(4, 6), r=num(1, 2, 2), b=num(0, 1, 0), e=num(2, 3, 3), d=num(1, 1, 2), t=num(2, 2, 3, 4), k=num(2), p=num(0, 1, 1, 0, 0, 2), l=real(4, 6), i=num(2, 0), z=num(1)),
    lambda b, o: b.add_reshape_dynamic(o, ['x', 's'], o), lambda b, o: b.add_tile(o, ['x', 'r'], o), lambda b, o: b.add_slice_dynamic(o, ['x', 'b', 'e'], o), lambda b, o: b.add_slice_dynamic(o, ['x', 'b', 'e', 'd'], o, begin_masks=[True, False, False], end_masks=[False, False, True]), lambda b, o: b.add_slice_dynamic(o, ['x', 'b'], o, end_ids=[2, 3, 4], strides=[1, 1, 2]),
    lambda b, o: b.add_broadcast_to_dynamic(o, ['x', 't'], o), lambda b, o: b.add_fill_dynamic(o, 's', o, 1.5), lambda b, o: b.add_range_dynamic(o, ['k'], o, start=0., step=.5), lambda b, o: b.add_range_dynamic(o, ['k', 'z'], o, step=.25), lambda b, o: b.add_constant_pad(o, ['x', 'p'], o, value=2.), lambda b, o: b.add_reshape_like(o, ['x', 'l'], o), lambda b, o: b.add_slice_by_size(o, ['x', 'z'], o, axis=1, size=2),
    lambda b, o: b.add_one_hot(o, ['i', 'k'], o, one_hot_vector_size=None, axis=0, on_value=2., off_value=-1.), lambda b, o: b.add_one_hot(o, ['i'], o, one_hot_vector_size=3, axis=0), (lambda b, o: b.add_topk(o[0], ['x', 'k'], o, axis=-1), 2), lambda b, o: b.add_slice_static(o, 'x', o, [0, 1, 0], [2, 3, 3], [1, 1, 1], [False] * 3, [False] * 3), lambda b, o: b.add_get_shape(o, 'x', o))
net('d_more', dict(x=I4, y=real(1, 4, 6, 6), a=real(1, 1, 4, 4)), lambda b, o: (b.add_load_constant_nd(o + 'w', o + 'w', real(6, 4, 3, 3), [6, 4, 3, 3]), b.add_convolution(o, 4, 6, 3, 3, 1, 1, 'same', 1, None, None, False, input_name=['x', o + 'w'], output_name=o)),
    lambda b, o: (b.add_convolution(o + 'c', 4, 6, 3, 3, 1, 1, 'same', 1, real(3, 3, 4, 6), real(6), True, input_name='x', output_name=o + 'c'), b.add_activation(o, 'TANH', o + 'c', o)), lambda b, o: (b.add_convolution(o + 'c', 4, 6, 3, 3, 1, 1, 'same', 1, real(3, 3, 4, 6), real(6), True, input_name='x', output_name=o + 'c'), b.add_batchnorm(o, 6, real(6), real(6), real(6), np.abs(real(6)) + .5, o + 'c', o)), lambda b, o: (b.add_convolution(o + 'c', 4, 6, 3, 3, 1, 1, 'same', 1, real(3, 3, 4, 6), real(6), True, input_name='x', output_name=o + 'c'), b.add_activation(o, 'PRELU', o + 'c', o, real(6))),
    lambda b, o: b.add_lrn(o, 'x', o, .5, .7, 4, k=1.), lambda b, o: b.add_bias(o, real(1), 'x', o, [1]), lambda b, o: b.add_scale(o, real(4, 6, 6), None, False, 'x', o, [4, 6, 6]), lambda b, o: b.add_activation(o, 'LINEAR', 'x', o, [1., 0.]), lambda b, o: b.add_activation(o, 'ELU', 'x', o, 1.), lambda b, o: b.add_activation(o, 'SCALED_TANH', 'x', o, [1., 1.]), lambda b, o: b.add_activation(o, 'SIGMOID_HARD', 'x', o, [1., 1.]), lambda b, o: b.add_activation(o, 'THRESHOLDEDRELU', 'x', o, 1.), lambda b, o: b.add_unary(o, 'x', o, 'power', alpha=1.), lambda b, o: b.add_unary(o, 'x', o, 'threshold', alpha=0.), lambda b, o: b.add_clip(o, 'x', o, 0., 1.), lambda b, o: b.add_clamped_relu(o, 'x', o, 0., 1.), lambda b, o: b.add_unary(o, 'x', o, 'log', epsilon=3.), lambda b, o: b.add_reduce_logsum(o, 'x', o, axes=[-1]))
net('d_fused', dict(v=real(5)), lambda b, o: (b.add_inner_product(o + 'c', real(3, 5), real(3), 5, 3, True, 'v', o + 'c'), b.add_activation(o, 'RELU', o + 'c', o)), lambda b, o: (b.add_inner_product(o + 'c', real(3, 5), real(3), 5, 3, True, 'v', o + 'c'), b.add_activation(o, 'TANH', o + 'c', o)), lambda b, o: (b.add_inner_product(o + 'c', real(3, 5), real(3), 5, 3, True, 'v', o + 'c'), b.add_activation(o, 'PRELU', o + 'c', o, real(3))), lambda b, o: (b.add_inner_product(o + 'c', real(3, 5), real(3), 5, 3, True, 'v', o + 'c'), b.add_batchnorm(o, 3, real(3), real(3), real(3), np.abs(real(3)) + .5, o + 'c', o)), old=True)
net('d_int8', dict(v=real(2, 5)), lambda b, o: b.add_inner_product(o, rng.randint(-128, 128, (3, 5)).astype(np.int8).tobytes(), real(3), 5, 3, True, 'v', o, int_8_dynamic_quantize=True, is_quantized_weight=True, quantization_type='linear', nbits=8, quant_scale=np.array([.01], F)), lambda b, o: b.add_batched_mat_mul(o, ['v'], o, weight_matrix_rows=5, weight_matrix_columns=3, W=rng.randint(-128, 128, (5, 3)).astype(np.int8).tobytes(), int_8_dynamic_quantize=True, is_quantized_weight=True, quantization_type='linear', nbits=8, quant_scale=np.array([.01], F)))
net('d_box', dict(x=I4, r=F([[[.1, .1, .9, .8]], [[0, .2, .5, 1]]]).reshape(2, 1, 4, 1, 1)), *[lambda b, o, m=m: (b.add_expand_dims(o + 'x', 'x', o + 'x', [0]), b.add_crop_resize(o, [o + 'x', 'r'], o, target_height=3, target_width=4, mode='ALIGN_ENDPOINTS_MODE', normalized_roi=True, box_indices_mode=m, spatial_scale=1.)) for m in ('CORNERS_HEIGHT_FIRST', 'CENTER_SIZE_WIDTH_FIRST')])
def leaves(way):
    def f(b, o):
        b.add_copy(o + 'a', 'x', o); b.add_load_constant_nd(o + 'n', o + 'n', num(0), [1]); lp = b.add_loop(o + 'l', max_iterations=5); body = NeuralNetworkBuilder(nn_spec=lp.loop.bodyNetwork, disable_rank5_shape_mapping=True)
        body.add_elementwise(o + '1', [o + 'n'], o + 't', 'ADD', alpha=1.); body.add_copy(o + '2', o + 't', o + 'n'); body.add_greater_than(o + '3', [o + 'n'], o + 'g', alpha=2.5); br = body.add_branch(o + 'b', o + 'g'); i = NeuralNetworkBuilder(nn_spec=br.branch.ifBranch, disable_rank5_shape_mapping=True)
        (i.add_loop_break if way else i.add_loop_continue)(o + 'x'); body.add_elementwise(o + '4', [o], o + 'u', 'MULTIPLY', alpha=1.5); body.add_copy(o + '5', o + 'u', o)
    return f
def until(b, o):
    b.add_copy(o + 'a', 'x', o); b.add_load_constant_nd(o + 'n', o + 'n', num(1), [1]); lp = b.add_loop(o + 'l'); cond = NeuralNetworkBuilder(nn_spec=lp.loop.conditionNetwork, disable_rank5_shape_mapping=True); cond.add_less_than(o + 'c', [o + 'n'], o + 'g', alpha=20.); lp.loop.conditionVar = o + 'g'
    body = NeuralNetworkBuilder(nn_spec=lp.loop.bodyNetwork, disable_rank5_shape_mapping=True); body.add_elementwise(o + '1', [o + 'n'], o + 't', 'MULTIPLY', alpha=3.); body.add_copy(o + '2', o + 't', o + 'n'); body.add_elementwise(o + '4', [o], o + 'u', 'ADD', alpha=1.5); body.add_copy(o + '5', o + 'u', o)
net('d_break', dict(x=T3), leaves(True)); net('d_continue', dict(x=T3), leaves(False)); net('d_until', dict(x=T3), until)

from coremltools.models.tree_ensemble import TreeEnsembleClassifier, TreeEnsembleRegressor
def wide(name, many, trees, per, depth, words=True, post=None):
    """Classes of which each leaf gives one or more."""
    def go():
        names = ['k%d' % i for i in range(many)] if words else list(range(10, 10 + many)); t = TreeEnsembleClassifier([('a', datatypes.Double()), ('b', datatypes.Double()), ('c', datatypes.Double())], names, [('label', datatypes.String() if words else datatypes.Int64()), ('odds', datatypes.Dictionary(datatypes.String() if words else datatypes.Int64()))])
        t.set_default_prediction_value([0.] * many)
        if post: t.set_post_evaluation_transform(post)
        def grow(q, i, d):
            if d == 0: t.add_leaf_node(q, i, {int(k): float(np.round(rng.uniform(-1, 1), 3)) for k in rng.choice(many, per, replace=False)}); return
            t.add_branch_node(q, i, int(rng.randint(3)), float(np.round(rng.uniform(0, 1), 3)), 'BranchOnValueLessThan', 2 * i + 1, 2 * i + 2); grow(q, 2 * i + 1, d - 1); grow(q, 2 * i + 2, d - 1)
        for q in range(trees): grow(q, 0, depth)
        g = {k: float(np.round(rng.uniform(0, 1), 2)) for k in 'abc'}; m = ct.models.MLModel(t.spec, compute_units=ct.ComputeUnit.CPU_ONLY); answer(m, name, g)
    attempt(name, go)
wide('w_seven', 7, 5, 1, 2); wide('w_two', 7, 3, 2, 2); wide('w_hundred', 100, 30, 1, 3, post='Classification_SoftMax'); wide('w_whole', 5, 4, 1, 2, words=False, post='Classification_SoftMax'); wide('w_log', 1 + 1, 3, 1, 2, post='Classification_SoftMaxWithZeroClassReference'); wide('w_some', 9, 4, 4, 1)
failed.close()
