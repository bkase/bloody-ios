"""The older kinds of Core ML models: networks of layers, trees, vectors, neighbors, and what prepares numbers.
  python make2.py OUT [NAME...]    as make.py. With LOCAL=1 the models are only written (OUT/source), not compiled or run."""
import os, sys
here = os.path.dirname(os.path.abspath(__file__)); src = open(os.path.join(here, 'make.py')).read()
exec(src[:src.index('def case(')])
LOCAL = os.environ.get('LOCAL')
if LOCAL:
    def compile_(m, name): os.makedirs(os.path.join(out, 'source'), exist_ok=True); m.save(os.path.join(out, 'source', name + '.mlmodel'))
ASK = """import CoreML
let c = MLModelConfiguration(); c.computeUnits = .cpuOnly; let a = CommandLine.arguments, m = try MLModel(contentsOf: URL(fileURLWithPath: a[1]), configuration: c)
let x = try MLMultiArray(shape: [NSNumber(value: a.count - 2)], dataType: .float32); for i in 2..<a.count { x[i - 2] = NSNumber(value: Double(a[i])!) }
let r = try m.prediction(from: MLDictionaryFeatureProvider(dictionary: ["x": x])); var o: [String: Any] = [:]
for k in r.featureNames where !k.hasPrefix("_") { let v = r.featureValue(for: k)!; o[k] = v.type == .string ? v.stringValue : Dictionary(uniqueKeysWithValues: v.dictionaryValue.map { ("\\($0.key)", $0.value.doubleValue) }) }
print(String(data: try JSONSerialization.data(withJSONObject: o), encoding: .utf8)!)
"""
def ask(name, given):
    import json, tempfile
    with tempfile.TemporaryDirectory() as d:
        open(os.path.join(d, 'ask.swift'), 'w').write(ASK); subprocess.run(['xcrun', 'swiftc', os.path.join(d, 'ask.swift'), '-o', os.path.join(d, 'ask')], check=True)
        return json.loads(subprocess.run([os.path.join(d, 'ask'), os.path.join(out, name + '.mlmodelc')] + [repr(float(v)) for v in given['x']], check=True, capture_output=True).stdout)
def answer(m, name, given):
    compile_(m, name); near = m.get_spec().WhichOneof('Type') == 'kNearestNeighborsClassifier'
    write(name, given, {} if LOCAL else ask(name, given) if near else m.predict(given))
def reads(n):
    """The names that the layers of a network read, also inside loops and branches."""
    r = set()
    for l in n.layers:
        r.update(l.input); w = l.WhichOneof('layer')
        if w == 'loop': r |= reads(l.loop.conditionNetwork) | reads(l.loop.bodyNetwork)
        if w == 'branch': r |= reads(l.branch.ifBranch) | reads(l.branch.elseBranch)
    return r
def net(name, given, *adds, old=False, classes=None, outs=None):
    """Each of `adds` is a function of the builder and the name of its result; one that does not work is left out and told."""
    def go():
        def build(which):
            n = [o for i in which for o in (['o%d' % i] if not isinstance(adds[i], tuple) else ['o%d_%d' % (i, j) for j in range(adds[i][1])])]
            b = NeuralNetworkBuilder([(k, datatypes.Array(*v.shape)) for k, v in given.items()], [(o, None) for o in n], disable_rank5_shape_mapping=not old, mode='classifier' if classes else None)
            for i in which:
                if isinstance(adds[i], tuple): adds[i][0](b, ['o%d_%d' % (i, j) for j in range(adds[i][1])])
                else: adds[i](b, 'o%d' % i)
            if classes: b.set_class_labels(classes, predicted_feature_name='label', prediction_blob=n[0])
            # Core ML refuses inputs that no layer reads ("Error in declaring input"), so only the others are declared.
            if not reads(b.nn_spec) & set(given): b.add_copy('unused', next(iter(given)), 'unused')
            need = {k: v for k, v in given.items() if k in reads(b.nn_spec)}; keep = [f for f in b.spec.description.input if f.name in need]
            del b.spec.description.input[:]; b.spec.description.input.extend(keep)
            return ct.models.MLModel(b.spec, compute_units=ct.ComputeUnit.CPU_ONLY), need
        good = []
        for i in range(len(adds)):
            try:
                m, need = build([i])
                if not LOCAL: m.predict(need)
                good.append(i)
            except Exception as e: print('  left out', name, i, repr(e)[:160], flush=True); failed.write('%s layer %d: %s\n' % (name, i, repr(e)[:600]))
        m, need = build(good); answer(m, name, need)
    attempt(name, go)
I4 = real(1, 4, 6, 6); I3 = real(4, 6, 6); T3 = real(2, 3, 4)
pic = dict(x=I4)
net('n_conv', pic,
    lambda b, o: b.add_convolution(o, 4, 6, 3, 3, 1, 1, 'valid', 1, real(3, 3, 4, 6), real(6), True, input_name='x', output_name=o),
    lambda b, o: b.add_convolution(o, 4, 6, 3, 3, 2, 2, 'same', 1, real(3, 3, 4, 6), None, False, input_name='x', output_name=o),
    lambda b, o: b.add_convolution(o, 4, 6, 3, 3, 2, 2, 'same', 1, real(3, 3, 4, 6), None, False, input_name='x', output_name=o, same_padding_asymmetry_mode='TOP_LEFT_HEAVY'),
    lambda b, o: b.add_convolution(o, 1, 4, 3, 3, 1, 1, 'valid', 4, real(3, 3, 1, 4), real(4), True, input_name='x', output_name=o, padding_top=1, padding_bottom=0, padding_left=2, padding_right=1),
    lambda b, o: b.add_convolution(o, 2, 6, 3, 1, 1, 1, 'valid', 2, real(3, 1, 2, 6), real(6), True, input_name='x', output_name=o, dilation_factors=[2, 1]),
    lambda b, o: b.add_convolution(o, 4, 6, 3, 3, 2, 2, 'same', 1, real(3, 3, 4, 6), real(6), True, is_deconv=True, input_name='x', output_name=o),
    lambda b, o: b.add_convolution(o, 4, 6, 4, 4, 2, 2, 'valid', 1, real(4, 4, 4, 6), None, False, is_deconv=True, input_name='x', output_name=o, padding_top=1, padding_bottom=1, padding_left=1, padding_right=1),
    lambda b, o: b.add_convolution(o, 4, 4, 3, 3, 2, 2, 'valid', 4, real(3, 3, 4, 1), None, False, is_deconv=True, input_name='x', output_name=o),
    lambda b, o: b.add_convolution(o, 4, 6, 3, 3, 2, 2, 'valid', 1, real(3, 3, 4, 6), None, False, is_deconv=True, output_shape=(12, 12), input_name='x', output_name=o))
def chain(b, o):
    b.add_convolution('c', 4, 6, 3, 3, 1, 1, 'same', 1, real(3, 3, 4, 6), None, False, input_name='x', output_name='c'); b.add_batchnorm('n', 6, real(6), real(6), real(6), np.abs(real(6)) + .5, 'c', 'n'); b.add_activation('r', 'RELU', 'n', 'r')
    b.add_convolution('d', 1, 6, 3, 3, 1, 1, 'same', 6, real(3, 3, 1, 6), None, False, input_name='r', output_name='d'); b.add_batchnorm('m', 6, real(6), real(6), real(6), np.abs(real(6)) + .5, 'd', 'm'); b.add_activation('l', 'LEAKYRELU', 'm', o, [.1])
def six(b, o):
    b.add_convolution('c6', 4, 6, 3, 3, 1, 1, 'same', 1, real(3, 3, 4, 6), None, False, input_name='x', output_name='c6'); b.add_activation('r6', 'RELU', 'c6', 'r6'); b.add_unary('t6', 'r6', 'u6', 'threshold', alpha=-6., scale=-1.); b.add_activation('l6', 'LINEAR', 'u6', o, [-1., 0.])
net('n_chain', pic, chain); net('n_chain6', pic, six)
net('n_pool', pic,
    lambda b, o: b.add_pooling(o, 3, 3, 2, 2, 'AVERAGE', 'SAME', 'x', o, exclude_pad_area=False),
    lambda b, o: b.add_pooling(o, 3, 3, 2, 2, 'AVERAGE', 'SAME', 'x', o),
    lambda b, o: b.add_pooling(o, 3, 2, 2, 1, 'MAX', 'SAME', 'x', o, same_padding_asymmetry_mode='TOP_LEFT_HEAVY'),
    lambda b, o: b.add_pooling(o, 3, 3, 2, 2, 'MAX', 'INCLUDE_LAST_PIXEL', 'x', o, padding_top=1, padding_bottom=1, padding_left=1, padding_right=1),
    lambda b, o: b.add_pooling(o, 3, 3, 2, 2, 'AVERAGE', 'INCLUDE_LAST_PIXEL', 'x', o),
    lambda b, o: b.add_pooling(o, 2, 2, 2, 2, 'L2', 'VALID', 'x', o),
    lambda b, o: b.add_pooling(o, 3, 3, 1, 1, 'AVERAGE', 'VALID', 'x', o, exclude_pad_area=False, padding_top=1, padding_bottom=2, padding_left=0, padding_right=1),
    lambda b, o: b.add_pooling(o, 0, 0, 0, 0, 'MAX', 'VALID', 'x', o, is_global=True), lambda b, o: b.add_pooling(o, 0, 0, 0, 0, 'L2', 'VALID', 'x', o, is_global=True))
net('n_acts', pic,
    lambda b, o: b.add_activation(o, 'PRELU', 'x', o, real(4, 1, 1)), lambda b, o: b.add_activation(o, 'PRELU', 'x', o, real(1, 1, 1), input_shape=[1, 4, 6, 6], output_shape=[1, 4, 6, 6]), lambda b, o: b.add_activation(o, 'PARAMETRICSOFTPLUS', 'x', o, [real(4, 1, 1), real(4, 1, 1)]),
    lambda b, o: b.add_softmax(o, 'x', o), lambda b, o: b.add_softmax_nd(o, 'x', o, 1), lambda b, o: b.add_softmax_nd(o, 'x', o, -1), lambda b, o: b.add_gelu(o, 'x', o), lambda b, o: b.add_gelu(o, 'x', o, 'TANH_APPROXIMATION'), lambda b, o: b.add_gelu(o, 'x', o, 'SIGMOID_APPROXIMATION'),
    lambda b, o: b.add_clamped_relu(o, 'x', o, .1, 1.), lambda b, o: b.add_clip(o, 'x', o, -.5, .7), lambda b, o: b.add_activation(o, 'RELU', 'x', o))
net('n_norm', pic,
    lambda b, o: b.add_batchnorm(o, 4, real(4), real(4), input_name='x', output_name=o, compute_mean_var=True, instance_normalization=True), lambda b, o: b.add_mvn(o, 'x', o, False, True), lambda b, o: b.add_mvn(o, 'x', o, False, False), lambda b, o: b.add_mvn(o, 'x', o, True, False),
    lambda b, o: b.add_l2_normalize(o, 'x', o, 1e-3), lambda b, o: b.add_lrn(o, 'x', o, 1e-2, .75, 5, 2.), lambda b, o: b.add_scale(o, real(4), real(4), True, 'x', o, [4], [4]), lambda b, o: b.add_scale(o, real(4, 6, 6), None, False, 'x', o, [4, 6, 6]), lambda b, o: b.add_scale(o, real(6, 6), real(6, 6), True, 'x', o, [1, 6, 6], [1, 6, 6]), lambda b, o: b.add_bias(o, real(4), 'x', o, [4]))
net('n_size', pic,
    lambda b, o: b.add_upsample(o, 2, 3, 'x', o, 'NN'), lambda b, o: b.add_upsample(o, 2, 3, 'x', o, 'BILINEAR'), lambda b, o: b.add_upsample(o, 2, 3, 'x', o, 'BILINEAR', 'ALIGN_CORNERS_TRUE'), lambda b, o: b.add_upsample(o, 2, 3, 'x', o, 'BILINEAR', 'ALIGN_CORNERS_FALSE'), lambda b, o: b.add_upsample(o, 1.5, 1.5, 'x', o, 'BILINEAR', 'ALIGN_CORNERS_FALSE'),
    lambda b, o: b.add_resize_bilinear(o, 'x', o, 4, 9, 'ALIGN_ENDPOINTS_MODE'), lambda b, o: b.add_resize_bilinear(o, 'x', o, 4, 9, 'STRICT_ALIGN_ENDPOINTS_MODE'), lambda b, o: b.add_resize_bilinear(o, 'x', o, 4, 9, 'UPSAMPLE_MODE'), lambda b, o: b.add_resize_bilinear(o, 'x', o, 4, 9, 'ROI_ALIGN_MODE'),
    lambda b, o: b.add_crop(o, 1, 0, 2, 1, 0, ['x'], o), lambda b, o: b.add_padding(o, 1, 2, 0, 1, 0, 'x', o, 'reflection'), lambda b, o: b.add_padding(o, 1, 2, 0, 1, 0, 'x', o, 'replication'),
    lambda b, o: b.add_reorganize_data(o, 'x', o, 'DEPTH_TO_SPACE', 2), lambda b, o: b.add_reorganize_data(o, 'x', o, 'PIXEL_SHUFFLE', 2), lambda b, o: b.add_reorganize_data(o, 'x', o, 'SPACE_TO_DEPTH', 3))
net('n_crops', dict(x=I4, r=np.float32([[.5, 1, 4, 3], [0, 0, 5, 5]]).reshape(2, 1, 4, 1, 1), y=real(1, 4, 3, 2)),
    lambda b, o: (b.add_expand_dims(o + 'x', 'x', o + 'x', [0]), b.add_crop_resize(o, [o + 'x', 'r'], o, 3, 4, 'ROI_ALIGN_MODE')), lambda b, o: (b.add_expand_dims(o + 'x', 'x', o + 'x', [0]), b.add_crop_resize(o, [o + 'x', 'r'], o, 3, 4, 'ALIGN_ENDPOINTS_MODE', False, 'CORNERS_WIDTH_FIRST', .5)), lambda b, o: (b.add_expand_dims(o + 'x', 'x', o + 'x', [0]), b.add_crop_resize(o, [o + 'x', 'r'], o, 3, 4, 'UPSAMPLE_MODE')))
net('n_crop2', dict(x=I3, y=real(4, 3, 2)), lambda b, o: b.add_crop(o, 0, 0, 0, 0, [1, 2], ['x', 'y'], o), old=True)   # Core ML takes this one only in the older form
net('n_shape', pic,
    lambda b, o: b.add_flatten(o, 0, 'x', o), lambda b, o: b.add_flatten(o, 1, 'x', o), lambda b, o: b.add_flatten_to_2d(o, 'x', o, 2), lambda b, o: b.add_reshape_static(o, 'x', o, [2, 8, 9]), lambda b, o: b.add_rank_preserving_reshape(o, 'x', o, [1, 8, 0, -1]), lambda b, o: b.add_transpose(o, [0, 2, 3, 1], 'x', o),
    (lambda b, o: b.add_split(o[0], 'x', o), 2), (lambda b, o: b.add_split_nd(o[0], 'x', o, 2, 3), 3), (lambda b, o: b.add_split_nd(o[0], 'x', o, 3, 2, [1, 5]), 2),
    lambda b, o: b.add_slice(o, 'x', o, 'channel', 1, 3, 1), lambda b, o: b.add_slice(o, 'x', o, 'height', 0, -1, 2), lambda b, o: b.add_slice(o, 'x', o, 'width', 1, 5, 3), lambda b, o: b.add_squeeze(o, 'x', o, [0]), lambda b, o: (b.add_squeeze(o + 's', 'x', o + 's', [0]), b.add_expand_dims(o, o + 's', o, [1, -1])), lambda b, o: b.add_get_shape(o, 'x', o),
    lambda b, o: b.add_slice_static(o, 'x', o, [0, -3, 0, 5], [1, 4, 4, 0], [1, 1, 2, -2], [False, False, True, False], [True, True, False, False], [True, False, False, False]))
net('n_five', dict(x=real(3, 1, 4, 2, 2), v=real(3, 1, 5, 1, 1)),   # sequences of pictures and of rows
    lambda b, o: b.add_permute(o, (0, 3, 1, 2), 'x', o), lambda b, o: b.add_permute(o, (1, 0, 2, 3), 'x', o), lambda b, o: b.add_reshape(o, 'x', o, (8, 2, 1), 0), lambda b, o: b.add_reshape(o, 'x', o, (8, 2, 1), 1), lambda b, o: b.add_reshape(o, 'x', o, (6, 4, 2, 1), 0), lambda b, o: b.add_sequence_repeat(o, 2, 'x', o),
    lambda b, o: b.add_elementwise(o, ['x', 'x'], o, 'CONCAT'), lambda b, o: b.add_inner_product(o, real(3, 5), real(3), 5, 3, True, 'v', o), lambda b, o: b.add_softmax(o, 'v', o), lambda b, o: b.add_flatten(o, 0, 'x', o),
    lambda b, o: b.add_reduce(o, 'x', o, 'CHW', 'sum'), lambda b, o: b.add_reduce(o, 'x', o, 'HW', 'avg'), lambda b, o: b.add_reduce(o, 'x', o, 'C', 'max'), lambda b, o: b.add_reduce(o, 'x', o, 'H', 'min'), lambda b, o: b.add_reduce(o, 'x', o, 'W', 'L2'), lambda b, o: b.add_reduce(o, 'x', o, 'W', 'logsum'), lambda b, o: b.add_reduce(o, 'x', o, 'C', 'argmax'), lambda b, o: b.add_reduce(o, 'x', o, 'W', 'prod'), lambda b, o: b.add_reduce(o, 'x', o, 'W', 'sumsquare'), lambda b, o: b.add_reduce(o, 'x', o, 'W', 'L1'))
net('n_unary', dict(x=np.abs(T3) + .1),
    *[(lambda m: lambda b, o: b.add_unary(o, 'x', o, m, alpha=.8, shift=.1, scale=1.5))(m) for m in ('sqrt', 'rsqrt', 'inverse', 'power', 'exp', 'log', 'abs', 'threshold')],
    *[(lambda m: lambda b, o: getattr(b, 'add_' + m)(o, 'x', o))(m) for m in ('floor', 'ceil', 'round', 'sign', 'exp2', 'erf', 'sin', 'cos', 'tan', 'atan', 'sinh', 'cosh', 'tanh', 'asinh', 'copy', 'where_nonzero')])
net('n_unary2', dict(x=np.clip(T3 / 2.1, -.9, .9)), *[(lambda m: lambda b, o: getattr(b, 'add_' + m)(o, 'x', o))(m) for m in ('asin', 'acos', 'atanh')]); net('n_unary3', dict(x=np.abs(T3) + 1.1), lambda b, o: b.add_acosh(o, 'x', o))
two = dict(x=T3, y=real(1, 3, 4), p=np.abs(real(2, 3, 4)) + .2)
net('n_pairs', two,
    *[(lambda m: lambda b, o: b.add_elementwise(o, ['x', 'p'], o, m))(m) for m in ('ADD', 'MULTIPLY', 'MAX', 'MIN', 'AVE')], *[(lambda m: lambda b, o: b.add_elementwise(o, ['x'], o, m, 1.5))(m) for m in ('ADD', 'MULTIPLY')], lambda b, o: b.add_elementwise(o, ['x', 'p', 'x'], o, 'ADD'),
    *[(lambda m: lambda b, o: getattr(b, 'add_%s_broadcastable' % m)(o, ['x', 'y'], o))(m) for m in ('add', 'subtract', 'multiply', 'divide', 'floor_div', 'mod', 'max', 'min')], lambda b, o: b.add_pow_broadcastable(o, ['p', 'y'], o),
    lambda b, o: b.add_less_than(o, ['x', 'y'], o), lambda b, o: b.add_less_than(o, ['x', 'y'], o, True), lambda b, o: b.add_greater_than(o, ['x', 'y'], o), lambda b, o: b.add_greater_than(o, ['x'], o, True, .5), lambda b, o: b.add_equal(o, ['x', 'x'], o), lambda b, o: b.add_not_equal(o, ['x', 'y'], o),
    lambda b, o: (b.add_less_than(o + 'a', ['x', 'y'], o + 'a'), b.add_greater_than(o + 'b', ['x'], o + 'b', False, 0.), b.add_logical(o + 'c', [o + 'a', o + 'b'], o + 'c', 'OR'), b.add_logical(o + 'd', [o + 'c'], o + 'd', 'NOT'), b.add_where_broadcastable(o, [o + 'd', 'x', 'y'], o)))
net('n_dot', dict(x=I4, y=real(1, 4, 6, 6)), lambda b, o: b.add_elementwise(o, ['x', 'y'], o, 'DOT'), lambda b, o: b.add_elementwise(o, ['x', 'y'], o, 'COS'), lambda b, o: b.add_elementwise(o, ['x', 'y'], o, 'CONCAT'))
net('n_folds', dict(x=T3), *[(lambda m, a: lambda b, o: getattr(b, 'add_reduce_' + m)(o, 'x', o, axes=a, keepdims=len(a) == 1))(m, a) for m, a in (('sum', [1]), ('mean', [0, 2]), ('max', [2]), ('min', [1, 2]), ('prod', [0]), ('l1', [2]), ('l2', [1]), ('sumsquare', [1]), ('logsumexp', [2]))], lambda b, o: b.add_reduce_sum(o, 'x', o, reduce_all=True, keepdims=False),
    lambda b, o: b.add_argmax(o, 'x', o, 1), lambda b, o: b.add_argmin(o, 'x', o, -1, False), lambda b, o: b.add_argsort(o, 'x', o, 2, True), (lambda b, o: b.add_topk(o[0], ['x'], o, 2, 2), 2), (lambda b, o: b.add_topk(o[0], ['x'], o, 1, 1, True), 2), lambda b, o: b.add_cumsum(o, ['x'], o, 1), lambda b, o: b.add_cumsum(o, ['x'], o, 2, True, True))
net('n_moves', dict(x=T3, y=T3 + 1, i=np.float32([1, 0]), j=np.float32(rng.randint(0, 3, (2, 3, 4))), k=np.float32([[1, 2], [0, 0]]), u=real(2, 2, 4)),
    lambda b, o: b.add_concat_nd(o, ['x', 'y'], o, 2), lambda b, o: b.add_concat_nd(o, ['x', 'y'], o, 1, True), lambda b, o: b.add_stack(o, ['x', 'y'], o, 1), lambda b, o: b.add_tile(o, 'x', o, [1, 2, 2]), lambda b, o: b.add_gather(o, ['x', 'i'], o, 1), lambda b, o: b.add_gather_along_axis(o, ['x', 'j'], o, 1), lambda b, o: b.add_gather_nd(o, ['x', 'k'], o),
    lambda b, o: b.add_scatter(o, ['x', 'i', 'u'], o, 1, 'ADD'), lambda b, o: b.add_scatter_along_axis(o, ['x', 'j', 'y'], o, 1, 'UPDATE'), lambda b, o: b.add_reverse(o, 'x', o, [False, True, True]), lambda b, o: b.add_reverse_sequence(o, ['x', 'i'], o, 0, 1), lambda b, o: b.add_sliding_windows(o, 'x', o, 1, 2, 1), lambda b, o: b.add_constant_pad(o, ['x'], o, 2., False, [0, 1, 1, 0, 0, 2]), lambda b, o: b.add_constant_pad(o, ['x'], o, 2., True, [0, 0, 0, 5, 6, 0]),
    lambda b, o: b.add_one_hot(o, ['i'], o, 3, -1, 2., -1.), lambda b, o: b.add_upper_triangular(o, 'x', o, 1), lambda b, o: b.add_lower_triangular(o, 'x', o, 0), lambda b, o: b.add_matrix_band_part(o, 'x', o, 1, 0), lambda b, o: b.add_slice_by_size(o, ['x', 'i1'] if False else ['x', 'i'], o, 1, 2) if False else b.add_copy(o, 'x', o),
    lambda b, o: b.add_broadcast_to_static(o, 'x', o, [2, 2, 3, 4]), lambda b, o: b.add_broadcast_to_like(o, ['i', 'j2'] if False else ['x', 'y'], o), lambda b, o: b.add_fill_like(o, 'x', o, 3.), lambda b, o: b.add_fill_static(o, o, [2, 2], 1.5), lambda b, o: b.add_range_static(o, o, end=7, start=1, step=2), lambda b, o: b.add_load_constant_nd(o, o, real(2, 3), [2, 3]))
W = lambda n, *s: [real(*s) for _ in range(n)]
seq = dict(x=real(5, 2, 3, 1, 1), h=real(1, 2, 4, 1, 1), c=real(1, 2, 4, 1, 1), h2=real(1, 2, 4, 1, 1), c2=real(1, 2, 4, 1, 1))
net('n_memory', seq,
    (lambda b, o: b.add_unilstm(o[0], W(4, 4, 4), W(4, 4, 3), W(4, 4), 4, 3, ['x', 'h', 'c'], o, output_all=True), 3), (lambda b, o: b.add_unilstm(o[0], W(4, 4, 4), W(4, 4, 3), W(4, 4), 4, 3, ['x', 'h', 'c'], o, output_all=False, reverse_input=True, forget_bias=True, peep=W(3, 4), cell_clip_threshold=1.5), 3), (lambda b, o: b.add_unilstm(o[0], W(4, 4, 4), W(4, 4, 3), W(4, 4), 4, 3, ['x', 'h', 'c'], o, output_all=True, reverse_input=True), 3),
    (lambda b, o: b.add_bidirlstm(o[0], W(4, 4, 4), W(4, 4, 3), W(4, 4), W(4, 4, 4), W(4, 4, 3), W(4, 4), 4, 3, ['x', 'h', 'c', 'h2', 'c2'], o, output_all=True), 5), (lambda b, o: b.add_gru(o[0], W(3, 4, 4), W(3, 4, 3), W(3, 4), 4, 3, ['x', 'h'], o, output_all=True), 2), (lambda b, o: b.add_gru(o[0], W(3, 4, 4), W(3, 4, 3), W(3, 4), 4, 3, ['x', 'h'], o, reverse_input=True), 2),
    (lambda b, o: b.add_simple_rnn(o[0], real(4, 4), real(4, 3), real(4), 4, 3, 'TANH', ['x', 'h'], o, output_all=True), 2), (lambda b, o: b.add_simple_rnn(o[0], real(4, 4), real(4, 3), None, 4, 3, 'SIGMOID', ['x', 'h'], o, output_all=True, reverse_input=True), 2))
net('n_mats', dict(x=T3, y=real(2, 4, 3), i=np.float32([[1], [4]]), v=real(2, 5)),
    lambda b, o: b.add_batched_mat_mul(o, ['x', 'y'], o), lambda b, o: b.add_batched_mat_mul(o, ['x', 'y'], o, True, True), lambda b, o: b.add_batched_mat_mul(o, ['x'], o, weight_matrix_rows=4, weight_matrix_columns=5, W=real(4, 5), bias=real(5)), lambda b, o: b.add_inner_product(o, real(3, 5), real(3), 5, 3, True, 'v', o), lambda b, o: (b.add_expand_dims(o + 'i', 'i', o + 'i', [2, 3]), b.add_embedding(o, real(3, 5), real(3), 5, 3, True, o + 'i', o)), lambda b, o: b.add_layer_normalization(o, 'x', o, [3, 4], real(3, 4), real(3, 4)))
net('n_conv3', dict(x=real(1, 2, 4, 5, 5)), lambda b, o: b.add_convolution3d(o, 2, 3, 2, 3, 3, real(3, 2, 2, 3, 3), real(3), True, input_name='x', output_name=o, padding_mode='same'), lambda b, o: b.add_convolution3d(o, 2, 3, 2, 3, 3, real(3, 2, 2, 3, 3), None, False, stride_depth=2, input_name='x', output_name=o),
    lambda b, o: b.add_pooling3d(o, 'x', o, 'MAX', 2, 2, 2, 2, 2, 2), lambda b, o: b.add_pooling3d(o, 'x', o, 'AVERAGE', 2, 2, 2, 1, 1, 1, 'same'), lambda b, o: b.add_global_pooling3d(o, 'x', o, 'AVERAGE'))
net('n_nms', dict(b=np.abs(real(1, 6, 4)), s=np.abs(real(1, 6, 2))), (lambda b, o: b.add_nms(o[0], ['b', 's'], o, .3, .2, 4), 4), (lambda b, o: b.add_nms(o[0], ['b', 's'], o, .3, .2, 4, True), 4))
# The older way in: a picture without its count, a row of channels.
net('n_three', dict(x=I3), lambda b, o: b.add_convolution(o, 4, 6, 3, 3, 1, 1, 'valid', 1, real(3, 3, 4, 6), real(6), True, input_name='x', output_name=o), lambda b, o: b.add_flatten(o, 0, 'x', o), lambda b, o: b.add_permute(o, (0, 2, 3, 1), 'x', o), lambda b, o: b.add_pooling(o, 2, 2, 2, 2, 'MAX', 'VALID', 'x', o), lambda b, o: b.add_softmax(o, 'x', o), old=True)
net('n_one', dict(x=real(5)), lambda b, o: b.add_inner_product(o, real(3, 5), real(3), 5, 3, True, 'x', o), lambda b, o: b.add_activation(o, 'SIGMOID', 'x', o), lambda b, o: b.add_softmax(o, 'x', o), old=True)
net('n_class', dict(x=I3), lambda b, o: (b.add_flatten('f', 0, 'x', 'f'), b.add_inner_product('i', real(3, 144), None, 144, 3, False, 'f', 'i'), b.add_softmax('s', 'i', o)), old=True, classes=['a', 'b', 'c'])
def loops(b, o):
    b.add_load_constant_nd('z', 'n', np.float32([0]), [1]); b.add_copy('y0', 'x', 'y')
    l = b.add_loop('loop', max_iterations=3); q = NeuralNetworkBuilder(nn_spec=l.loop.bodyNetwork, disable_rank5_shape_mapping=True); q.add_elementwise('m', ['y'], 't', 'MULTIPLY', 1.5); q.add_copy('w', 't', 'y'); b.add_copy(o, 'y', o)
def branch(b, o):
    b.add_reduce_sum('s', 'x', 's', reduce_all=True, keepdims=False); b.add_greater_than('g', ['s'], 'g', alpha=0.)
    l = b.add_branch('br', 'g'); NeuralNetworkBuilder(nn_spec=l.branch.ifBranch, disable_rank5_shape_mapping=True).add_activation('p', 'LINEAR', 'x', o, [2., 0.]); NeuralNetworkBuilder(nn_spec=l.branch.elseBranch, disable_rank5_shape_mapping=True).add_activation('q', 'LINEAR', 'x', o, [-1., 1.])
net('n_flow', dict(x=T3), loops, branch)
def packed():
    from coremltools.models.neural_network import quantization_utils as q
    means = q._get_kmeans_lookup_table_and_weight; q._get_kmeans_lookup_table_and_weight = lambda *a, **k: (lambda t, w: (np.asarray(t).reshape(-1), w))(*means(*a, **k))
    for bits, mode in ((16, 'linear'), (8, 'linear'), (8, 'kmeans_lut'), (4, 'linear'), (2, 'kmeans')):
        b = NeuralNetworkBuilder([('x', datatypes.Array(4, 6, 6))], [('y', None)]); rs = np.random.RandomState(3)
        b.add_convolution('c', 4, 6, 3, 3, 1, 1, 'valid', 1, rs.uniform(-1, 1, (3, 3, 4, 6)), rs.uniform(-1, 1, 6), True, input_name='x', output_name='c'); b.add_flatten('f', 0, 'c', 'f'); b.add_inner_product('i', rs.uniform(-1, 1, (3, 96)), None, 96, 3, False, 'f', 'y')
        try: m = q.quantize_weights(ct.models.MLModel(b.spec, skip_model_load=True), bits, mode if mode != 'kmeans_lut' else 'linear_lut'); spec = m.get_spec() if hasattr(m, 'get_spec') else m; answer(ct.models.MLModel(spec, compute_units=ct.ComputeUnit.CPU_ONLY), 'n_packed%d%s' % (bits, mode[0]), dict(x=I3))
        except Exception as e: print('  left out n_packed', bits, mode, repr(e)[:200], flush=True); failed.write('n_packed %d %s %r\n' % (bits, mode, e))
attempt('n_packed', packed)

# ---- trees: each kind of knot, so that the compiled form can be read ----
from coremltools.models.tree_ensemble import TreeEnsembleClassifier, TreeEnsembleRegressor
WAYS = ['LessThanEqual', 'LessThan', 'GreaterThanEqual', 'GreaterThan', 'Equal', 'NotEqual']
def leaf(r, t, n, v): r.add_leaf_node(t, n, v)
def tree(name, build, features=2, labels=None, given=None):
    def go():
        ins = [(chr(97 + i), datatypes.Double()) for i in range(features)]
        r = TreeEnsembleClassifier(ins, labels, ['label', 'odds']) if labels else TreeEnsembleRegressor(ins, 'y')
        r.set_default_prediction_value([0.] * len(labels) if labels else 0.)
        build(r); answer(ct.models.MLModel(r.spec, compute_units=ct.ComputeUnit.CPU_ONLY), name, given or {chr(97 + i): float(np.round(rng.uniform(0, 1), 2)) for i in range(features)})
    attempt(name, go)
def stump(way, feature=0, missing=False): return lambda r: (r.add_branch_node(0, 0, feature, .25, 'BranchOnValue' + way, 1, 2, missing_value_tracks_true_child=missing), leaf(r, 0, 1, 10.), leaf(r, 0, 2, 20.))
for w in WAYS: tree('t_' + w, stump(w))
for f in range(1, 9): tree('t_f%d' % f, stump('LessThanEqual', f), 9)
tree('t_miss', stump('LessThanEqual', 0, True))
def left(r): r.add_branch_node(0, 0, 0, .25, 'BranchOnValueLessThanEqual', 1, 2); r.add_branch_node(0, 1, 1, .5, 'BranchOnValueLessThanEqual', 3, 4); leaf(r, 0, 2, 1.); leaf(r, 0, 3, 2.); leaf(r, 0, 4, 3.)
def right(r): r.add_branch_node(0, 0, 0, .25, 'BranchOnValueLessThanEqual', 1, 2); leaf(r, 0, 1, 1.); r.add_branch_node(0, 2, 1, .5, 'BranchOnValueLessThanEqual', 3, 4); leaf(r, 0, 3, 2.); leaf(r, 0, 4, 3.)
def full(r):
    for i in range(7): r.add_branch_node(0, i, i % 3, .1 * i + .05, 'BranchOnValueLessThanEqual', 2 * i + 1, 2 * i + 2)
    for i in range(7, 15): leaf(r, 0, i, float(i))
def fullless(r):
    for i in range(3): r.add_branch_node(0, i, i, .1 * i + .05, 'BranchOnValueLessThan', 2 * i + 1, 2 * i + 2)
    for i in range(3, 7): leaf(r, 0, i, float(i))
def alone(r): leaf(r, 0, 0, 7.); r.add_branch_node(1, 0, 0, .25, 'BranchOnValueLessThanEqual', 1, 2); leaf(r, 1, 1, 1.); leaf(r, 1, 2, 2.)
def many(r):
    s = np.random.RandomState(5)
    for t in range(12):
        n = [0]
        def grow(i, deep):
            if deep == 0 or s.uniform() < .25: leaf(r, t, i, float(np.round(s.uniform(-1, 1), 3))); return
            a, c = n[0] + 1, n[0] + 2; n[0] += 2; r.add_branch_node(t, i, int(s.randint(0, 5)), float(np.round(s.uniform(0, 1), 3)), 'BranchOnValue' + WAYS[int(s.randint(0, 4))], a, c); grow(a, deep - 1); grow(c, deep - 1)
        grow(0, 4)
tree('t_left', left); tree('t_right', right); tree('t_full', full, 3); tree('t_fullless', fullless, 3); tree('t_only', alone); tree('t_many', many, 5)
def one_class(r): r.add_branch_node(0, 0, 0, .25, 'BranchOnValueLessThanEqual', 1, 2); r.add_leaf_node(0, 1, 0, .7) if False else r.add_leaf_node(0, 1, {0: .7}); r.add_leaf_node(0, 2, {1: .3})
def soft_class(r): r.set_post_evaluation_transform('Classification_SoftMax'); one_class(r)
tree('t_class', one_class, 2, ['no', 'yes', 'maybe']); tree('t_soft', soft_class, 2, ['no', 'yes', 'maybe']); tree('t_whole', one_class, 2, [3, 7])

# ---- the other kinds ----
D = datatypes
def plain(name, given, outs, fill, best=None, odds=None):
    def go():
        s = ct.proto.Model_pb2.Model(); s.specificationVersion = 1
        def add(d, n, v):
            f = d.add(); f.name = n
            if v == 'text': f.type.stringType.MergeFromString(b'')
            elif v == 'number': f.type.doubleType.MergeFromString(b'')
            elif v == 'whole': f.type.int64Type.MergeFromString(b'')
            elif v == 'places': f.type.dictionaryType.int64KeyType.MergeFromString(b'')
            elif v == 'map': f.type.dictionaryType.stringKeyType.MergeFromString(b'')
            else: f.type.multiArrayType.shape.append(v); f.type.multiArrayType.dataType = 65600
        for k, v in given.items(): add(s.description.input, k, 'text' if isinstance(v, str) else 'whole' if isinstance(v, int) else 'number' if isinstance(v, float) else 'map' if isinstance(v, dict) else len(v))
        for k, v in outs.items(): add(s.description.output, k, v)
        if best: s.description.predictedFeatureName = best
        if odds: s.description.predictedProbabilitiesName = odds
        fill(s); answer(ct.models.MLModel(s, compute_units=ct.ComputeUnit.CPU_ONLY), name, given)
    attempt(name, go)
V = np.float64([.5, -2, 3])
def norm(k): return lambda s: setattr(s.normalizer, 'normType', k)
for k in range(3): plain('c_norm%d' % k, dict(x=V), dict(y=3), norm(k))
plain('c_impute', dict(x=np.float64([.5, -1, 3])), dict(y=3), lambda s: (s.imputer.imputedDoubleArray.vector.extend([7, 8, 9]), setattr(s.imputer, 'replaceDoubleValue', -1)))
plain('c_onehot', dict(x='b'), dict(y=3), lambda s: s.oneHotEncoder.stringCategories.vector.extend(['a', 'b', 'c'])); plain('c_onehot2', dict(x=7), dict(y=3), lambda s: s.oneHotEncoder.int64Categories.vector.extend([5, 6, 7]))
plain('c_category', dict(x='b'), dict(y='whole'), lambda s: (s.categoricalMapping.stringToInt64Map.map.update({'a': 4, 'b': 9}), setattr(s.categoricalMapping, 'int64Value', -1))); plain('c_category2', dict(x=9), dict(y='text'), lambda s: (s.categoricalMapping.int64ToStringMap.map.update({4: 'a', 9: 'b'}), setattr(s.categoricalMapping, 'strValue', 'none')))
def cols(s):
    for n, d in (('a', 1), ('v', 3), ('b', 1)): c = s.featureVectorizer.inputList.add(); c.inputColumn = n; c.inputDimensions = d
plain('c_columns', dict(a=1.5, v=V, b=2.5), dict(y=5), cols); plain('c_extract', dict(x=V), dict(y=2), lambda s: s.arrayFeatureExtractor.extractIndex.extend([2, 0])); plain('c_map', dict(x={'b': 2., 'z': 1.}), dict(y='places'), lambda s: s.dictVectorizer.stringToIndex.vector.extend(['a', 'b', 'c'])); plain('c_same', dict(x=V), dict(x=3) if False else dict(y=3), lambda s: s.identity.MergeFromString(b''))
def line3(enc, tr):
    def f(s):
        g = s.glmClassifier
        for r in ([.5, -1, 1], [.2, .3, -.4]) + (([.1, .1, .1],) if enc else ()): g.weights.add().value.extend(r)
        g.offset.extend([.25, -.5] + ([.1] if enc else [])); g.classEncoding = enc; g.postEvaluationTransform = tr; g.stringClassLabels.vector.extend(['no', 'yes', 'maybe'])
    return f
for enc in (0, 1):
    for tr in (0, 1): plain('c_lines%d%d' % (enc, tr), dict(x=V), dict(label='text', odds='map'), line3(enc, tr), 'label', 'odds')
plain('c_logit', dict(x=V), dict(y='number'), lambda s: (s.glmRegressor.weights.add().value.extend([.5, -1, .2]), s.glmRegressor.offset.append(.25), setattr(s.glmRegressor, 'postEvaluationTransform', 1)), 'y')
def svr(kind):
    def f(s):
        g = s.supportVectorRegressor; k = g.kernel
        if kind == 0: k.linearKernel.MergeFromString(b'')
        elif kind == 1: k.rbfKernel.gamma = .3
        elif kind == 2: k.polyKernel.degree = 2; k.polyKernel.c = .5; k.polyKernel.gamma = .3
        else: k.sigmoidKernel.gamma = .3; k.sigmoidKernel.c = .1
        for r in ([.5, -1, 1], [.2, .3, -.4]): g.denseSupportVectors.vectors.add().values.extend(r)
        g.coefficients.alpha.extend([.7, -.3]); g.rho = .2
    return f
for k in range(4): plain('c_svr%d' % k, dict(x=V), dict(y='number'), svr(k), 'y')
def svc(prob):
    def f(s):
        g = s.supportVectorClassifier; g.kernel.rbfKernel.gamma = .3; g.numberOfSupportVectorsPerClass.extend([1, 2, 1])
        for r in ([.5, -1, 1], [.2, .3, -.4], [1, 1, 1], [0, -2, 2]): g.denseSupportVectors.vectors.add().values.extend(r)
        g.coefficients.add().alpha.extend([.7, -.3, -.4, -.5]); g.coefficients.add().alpha.extend([.6, .2, .1, -.9]); g.rho.extend([.1, .2, -.1]); g.stringClassLabels.vector.extend(['no', 'yes', 'maybe'])
        if prob: g.probA.extend([-1.5, -2, -1]); g.probB.extend([.1, .2, .3])
    return f
plain('c_svc', dict(x=V), dict(label='text', odds='map'), svc(True), 'label', 'odds'); plain('c_svc0', dict(x=V), dict(label='text'), svc(False), 'label')
def near(w, tree_):
    def f(s):
        s.specificationVersion = 4; k = s.kNearestNeighborsClassifier; n = k.nearestNeighborsIndex; n.numberOfDimensions = 3; n.squaredEuclideanDistance.MergeFromString(b'')
        for r in ([.5, -1, 1], [.2, .3, -.4], [1, -1, 1], [0, -2, 2], [1, -2, 3]): n.floatSamples.add().vector.extend(r)
        (n.singleKdTreeIndex if tree_ else n.linearIndex).MergeFromString(b'')
        if tree_: n.singleKdTreeIndex.leafSize = 2
        k.numberOfNeighbors.defaultValue = 3; k.numberOfNeighbors.range.minValue = 1; k.numberOfNeighbors.range.maxValue = 5
        k.stringClassLabels.vector.extend(['no', 'yes', 'no', 'yes', 'no']); k.defaultStringLabel = 'none'; (k.inverseDistanceWeighting if w else k.uniformWeighting).MergeFromString(b'')
        f0 = s.description.input[0]; f0.type.multiArrayType.dataType = 65568
    return f
plain('c_near', dict(x=V), dict(label='text', odds='map'), near(0, 0), 'label', 'odds'); plain('c_near2', dict(x=V), dict(label='text', odds='map'), near(1, 1), 'label', 'odds')
failed.close()
