"""Makes small Core ML models of our own that use each operation once, and writes down what Core ML answers.
  python make.py OUT [NAME...]     OUT/NAME.mlmodelc and OUT/NAME.txt; OUT/failed.txt for what did not work."""
import sys, os, shutil, traceback, subprocess
import numpy as np
import coremltools as ct
from coremltools.converters.mil import Builder as mb
from coremltools.converters.mil.mil import types, Program, Function, get_new_symbol
from coremltools.models import datatypes
from coremltools.models.neural_network import NeuralNetworkBuilder
out = sys.argv[1]; only = set(sys.argv[2:]); os.makedirs(out, exist_ok=True)
failed = open(os.path.join(out, 'failed.txt'), 'a')
rng = np.random.RandomState(7)
def real(*s, lo=-2, hi=2): return np.round(rng.uniform(lo, hi, s), 3).astype(np.float32)
def ints(*s, lo=0, hi=5): return rng.randint(lo, hi, s).astype(np.int32)

def flat(v): return ' '.join('%.7g' % x for x in np.asarray(v).reshape(-1).tolist())
def write(name, given, got, model=None):
    with open(os.path.join(out, name + '.txt'), 'w') as f:
        for way, d in (('in', given), ('out', got)):
            for k in sorted(d):
                v = d[k]
                if isinstance(v, dict): f.write('%s %s map : %s\n' % (way, k, ' '.join('%s=%.7g' % (a, v[a]) for a in sorted(v))))
                elif isinstance(v, (str, bytes)): f.write('%s %s text : %s\n' % (way, k, v))
                elif isinstance(v, (int, float)): f.write('%s %s number : %.7g\n' % (way, k, v))
                else:
                    v = np.asarray(v); f.write('%s %s %s %s : %s\n' % (way, k, v.dtype, ' '.join(map(str, v.shape)), flat(v)))
def compile_(model, name):
    p = os.path.join(out, 'source', name + ('.mlpackage' if model.get_spec().WhichOneof('Type') == 'mlProgram' else '.mlmodel'))
    shutil.rmtree(p, ignore_errors=True); os.makedirs(os.path.dirname(p), exist_ok=True)
    model.save(p)
    to = os.path.join(out, name + '.mlmodelc'); shutil.rmtree(to, ignore_errors=True)
    subprocess.run(['xcrun', 'coremlcompiler', 'compile', p, out], check=True, stdout=subprocess.DEVNULL)
    return p
def attempt(name, f):
    if only and name not in only: return
    try: f(); print('ok', name, flush=True)
    except Exception as e:
        print('NOT', name, repr(e)[:200], flush=True); failed.write(name + '\n' + traceback.format_exc()[-1500:] + '\n'); failed.flush()

def case(name, given, body, target=ct.target.iOS17, precision=ct.precision.FLOAT32, **more):
    def go():
        specs = []
        for k, v in given.items():
            t = {np.dtype('float32'): types.fp32, np.dtype('int32'): types.int32}[v.dtype]
            specs.append(mb.TensorSpec(shape=v.shape, dtype=t))
        import inspect
        names = list(given)
        src = 'def prog(%s):\n    return body(%s)\n' % (', '.join(names), ', '.join(names))
        space = {'body': body}; exec(src, space)
        prog = mb.program(input_specs=specs, opset_version=target)(space['prog'])
        m = ct.convert(prog, convert_to='mlprogram', minimum_deployment_target=target, compute_precision=precision, compute_units=ct.ComputeUnit.CPU_ONLY, **more)
        compile_(m, name)
        write(name, given, m.predict(given))
    attempt(name, go)

A = real(2, 3, 4); P = np.abs(A) + 0.1; U = np.clip(A / 2.1, -.95, .95)
case('unary1', dict(x=A), lambda x: (mb.relu(x=x), mb.relu6(x=mb.mul(x=x, y=5.)), mb.elu(x=x, alpha=.7), mb.leaky_relu(x=x, alpha=.2), mb.gelu(x=x), mb.gelu(x=x, mode='TANH_APPROXIMATION'), mb.gelu(x=x, mode='SIGMOID_APPROXIMATION'), mb.sigmoid(x=x), mb.sigmoid_hard(x=x, alpha=.3, beta=.4), mb.silu(x=x), mb.softplus(x=x), mb.softsign(x=x), mb.scaled_tanh(x=x, alpha=1.5, beta=.7), mb.thresholded_relu(x=x, alpha=.5), mb.clamped_relu(x=x, alpha=.2, beta=1.), mb.linear_activation(x=x, alpha=2., beta=1.)))
case('unary2', dict(x=A), lambda x: (mb.abs(x=x), mb.atan(x=x), mb.ceil(x=x), mb.floor(x=x), mb.round(x=mb.mul(x=x, y=2.5)), mb.cos(x=x), mb.sin(x=x), mb.tan(x=x), mb.cosh(x=x), mb.sinh(x=x), mb.tanh(x=x), mb.erf(x=x), mb.exp(x=x), mb.exp2(x=x), mb.sign(x=x), mb.square(x=x), mb.clip(x=x, alpha=-.5, beta=.5), mb.threshold(x=x, alpha=.25)))
case('unary3', dict(x=P, y=U), lambda x, y: (mb.sqrt(x=x), mb.rsqrt(x=x), mb.log(x=x), mb.inverse(x=x), mb.acos(x=y), mb.asin(x=y), mb.atanh(x=y)))
case('softmaxes', dict(x=A), lambda x: (mb.softmax(x=x, axis=-1), mb.softmax(x=x, axis=1), mb.softmax(x=x, axis=0)))
case('channels', dict(x=real(2, 3, 2, 2)), lambda x: (mb.prelu(x=x, alpha=np.float32([.1, .2, .3])), mb.softplus_parametric(x=x, alpha=np.float32([1, 2, 3]), beta=np.float32([.5, 1, 2]))))
case('binary1', dict(x=A, y=np.where(np.abs(real(3, 1)) < .1, .5, real(3, 1)).astype(np.float32)), lambda x, y: (mb.add(x=x, y=y), mb.sub(x=x, y=y), mb.mul(x=x, y=y), mb.real_div(x=x, y=y), mb.floor_div(x=x, y=y), mb.mod(x=x, y=y), mb.maximum(x=x, y=y), mb.minimum(x=x, y=y), mb.pow(x=mb.abs(x=x), y=y)))
case('binary2', dict(x=ints(2, 3, lo=-7, hi=8), y=ints(2, 3, lo=1, hi=5)), lambda x, y: (mb.add(x=x, y=y), mb.sub(x=x, y=y), mb.mul(x=x, y=y), mb.floor_div(x=x, y=y), mb.mod(x=x, y=y), mb.maximum(x=x, y=y), mb.minimum(x=x, y=y), mb.cast(x=mb.greater(x=x, y=y), dtype='int32'), mb.cast(x=x, dtype='fp32')))
def compares(x, y):
    g, l = mb.greater(x=x, y=y), mb.less(x=x, y=y)
    c = lambda v: mb.cast(x=v, dtype='int32')
    return tuple(c(v) for v in (mb.equal(x=x, y=y), mb.not_equal(x=x, y=y), g, mb.greater_equal(x=x, y=y), l, mb.less_equal(x=x, y=y), mb.logical_and(x=g, y=l), mb.logical_or(x=g, y=l), mb.logical_xor(x=g, y=l), mb.logical_not(x=g))) + (mb.select(cond=g, a=x, b=y), c(mb.cast(x=x, dtype='bool')), c(x))
case('compares', dict(x=np.round(A), y=np.round(real(2, 3, 4))), compares)
case('reduce1', dict(x=A), lambda x: tuple(getattr(mb, 'reduce_' + n)(x=x, axes=[1, 2], keep_dims=False) for n in 'sum mean max min prod l1_norm l2_norm sum_square log_sum_exp'.split()) + (mb.reduce_sum(x=x, axes=[0], keep_dims=True), mb.reduce_max(x=x, axes=[-1], keep_dims=True), mb.reduce_mean(x=x, axes=[0, 1, 2], keep_dims=True)))
case('reduce2', dict(x=P), lambda x: (mb.reduce_log_sum(x=x, axes=[1]), mb.reduce_argmax(x=x, axis=1), mb.reduce_argmin(x=x, axis=-1, keep_dims=True), mb.argsort(x=x, axis=-1), mb.argsort(x=x, axis=1, ascending=True), mb.cumsum(x=x, axis=1), mb.cumsum(x=x, axis=2, exclusive=True, reverse=True)))
case('topk', dict(x=A), lambda x: mb.topk(x=x, k=2, axis=-1) + mb.topk(x=x, k=2, axis=1, ascending=True))
X2 = real(1, 4, 7, 6)
W = real(6, 4, 3, 2); G = real(8, 2, 3, 3); D = real(4, 1, 3, 3)
case('conv1', dict(x=X2), lambda x: (mb.conv(x=x, weight=W, pad_type='valid'), mb.conv(x=x, weight=W, bias=real(6), strides=[2, 1], pad_type='same'), mb.conv(x=x, weight=W, strides=[2, 2], pad_type='same_lower'), mb.conv(x=x, weight=G, groups=2, pad_type='custom', pad=[1, 0, 2, 1]), mb.conv(x=x, weight=D, groups=4, dilations=[2, 1], pad_type='same'), mb.conv(x=x, weight=W, dilations=[2, 2], pad_type='valid')))
case('conv2', dict(x=real(2, 3, 9), y=real(1, 2, 4, 5, 4)), lambda x, y: (mb.conv(x=x, weight=real(5, 3, 4), strides=[2], pad_type='same'), mb.conv(x=x, weight=real(2, 3, 3), pad_type='custom', pad=[2, 0]), mb.conv(x=y, weight=real(3, 2, 2, 3, 2), strides=[1, 2, 1], pad_type='same')))
case('deconv', dict(x=real(1, 4, 3, 4), y=real(1, 3, 5)), lambda x, y: (mb.conv_transpose(x=x, weight=real(4, 2, 3, 3), strides=[2, 2], pad_type='valid'), mb.conv_transpose(x=x, weight=real(4, 2, 3, 3), strides=[2, 2], pad_type='same', bias=real(2)), mb.conv_transpose(x=x, weight=real(4, 2, 4, 4), strides=[2, 2], pad_type='custom', pad=[1, 1, 1, 1]), mb.conv_transpose(x=x, weight=real(4, 1, 2, 2), groups=4, strides=[2, 2], pad_type='valid'), mb.conv_transpose(x=y, weight=real(3, 2, 4), strides=[3], pad_type='valid')))
def pools(x):
    r = []
    for f in (mb.max_pool, mb.avg_pool, mb.l2_pool):
        r += [f(x=x, kernel_sizes=[2, 2], strides=[2, 2], pad_type='valid'), f(x=x, kernel_sizes=[3, 2], strides=[2, 1], pad_type='same'), f(x=x, kernel_sizes=[3, 3], strides=[2, 2], pad_type='custom', pad=[1, 1, 1, 1])]
    r += [mb.avg_pool(x=x, kernel_sizes=[3, 3], strides=[2, 2], pad_type='custom', pad=[1, 1, 1, 1], exclude_padding_from_average=True), mb.max_pool(x=x, kernel_sizes=[2, 2], strides=[2, 2], pad_type='valid', ceil_mode=True), mb.avg_pool(x=x, kernel_sizes=[3, 3], strides=[2, 2], pad_type='custom', pad=[1, 1, 1, 1], ceil_mode=True), mb.avg_pool(x=x, kernel_sizes=[2, 3], strides=[2, 2], pad_type='same_lower')]
    return tuple(r)
case('pools', dict(x=X2), pools)
case('norms', dict(x=real(2, 4, 3, 3)), lambda x: (mb.batch_norm(x=x, mean=real(4), variance=np.abs(real(4)) + 1, gamma=real(4), beta=real(4)), mb.instance_norm(x=x, gamma=real(4), beta=real(4)), mb.l2_norm(x=x), mb.layer_norm(x=x, axes=[2, 3], gamma=real(3, 3), beta=real(3, 3)), mb.layer_norm(x=x, axes=[-1], epsilon=1e-3), mb.local_response_norm(x=x, size=3, alpha=.1, beta=.6, k=1.2)))
case('products', dict(x=real(2, 3, 4), y=real(2, 4, 5), v=real(4)), lambda x, y, v: (mb.matmul(x=x, y=y), mb.matmul(x=x, y=x, transpose_y=True), mb.matmul(x=x, y=x, transpose_x=True), mb.matmul(x=x, y=mb.expand_dims(x=v, axes=[1])), mb.linear(x=x, weight=real(6, 4), bias=real(6)), mb.linear(x=x, weight=real(2, 4))))
case('einsum', dict(x=real(2, 3, 4, 5), y=real(2, 5, 4, 6)), lambda x, y: mb.einsum(values=(x, y), equation='nchw,nwhu->nchu'))
case('shapes1', dict(x=A), lambda x: (mb.reshape(x=x, shape=[4, -1]), mb.reshape(x=x, shape=[0, 12, 1][:2] + [1]), mb.expand_dims(x=x, axes=[0, 2]), mb.squeeze(x=mb.expand_dims(x=x, axes=[1]), axes=[1]), mb.transpose(x=x, perm=[2, 0, 1]), mb.reverse(x=x, axes=[0, 2]), mb.reverse_sequence(x=x, lengths=[1, 3], seq_axis=1, batch_axis=0), mb.tile(x=x, reps=[1, 2, 2]), mb.flatten2d(x=x, axis=2), mb.band_part(x=x, lower=0, upper=1), mb.identity(x=x), mb.sliding_windows(x=x, axis=2, size=2, stride=2)))
case('shapes2', dict(x=A, y=real(2, 3, 4)), lambda x, y: (mb.concat(values=(x, y), axis=1), mb.concat(values=(x, y), axis=-1, interleave=True), mb.stack(values=(x, y), axis=1)) + tuple(mb.split(x=x, num_splits=2, axis=2)) + tuple(mb.split(x=x, split_sizes=[1, 2], axis=1)))
case('slices', dict(x=real(3, 4, 5)), lambda x: (mb.slice_by_index(x=x, begin=[0, 1, 0], end=[2, 4, 5], stride=[1, 2, 1]), mb.slice_by_index(x=x, begin=[-1, 0, 4], end=[0, 0, 0], stride=[1, 1, -2], end_mask=[True, True, True]), mb.slice_by_index(x=x, begin=[1, 0, 0], end=[0, 0, 0], end_mask=[False, True, True], squeeze_mask=[True, False, False]), mb.slice_by_size(x=x, begin=[1, 1, 2], size=[1, -1, 2]), mb.slice_by_index(x=x, begin=[0, 0, -3], end=[0, 0, -1], begin_mask=[True, True, False], end_mask=[True, True, False])))
case('pads', dict(x=real(1, 2, 3, 4)), lambda x: (mb.pad(x=x, pad=[1, 0, 2, 1]), mb.pad(x=x, pad=[1, 1, 2, 1], mode='reflect'), mb.pad(x=x, pad=[1, 0, 2, 1], mode='replicate'), mb.pad(x=x, pad=[1, 1, 0, 1, 0, 0, 1, 0], constant_val=3.)))
case('blocks', dict(x=real(1, 8, 4, 4), y=real(4, 2, 3, 3)), lambda x, y: (mb.depth_to_space(x=x, block_size=2), mb.space_to_depth(x=x, block_size=2), mb.pixel_shuffle(x=x, upscale_factor=2), mb.pixel_unshuffle(x=x, downscale_factor=np.uint32(2)), mb.space_to_batch(x=x, block_shape=[2, 2], paddings=[[0, 0], [1, 1]]), mb.batch_to_space(x=y, block_shape=[2, 2], crops=[[0, 1], [1, 0]])))
case('gathers', dict(x=real(3, 4, 2), i=ints(2, 2, hi=3)), lambda x, i: (mb.gather(x=x, indices=i, axis=0), mb.gather(x=x, indices=np.int32([1, -1, 0]), axis=1), mb.gather(x=x, indices=np.int32(1), axis=2), mb.gather_nd(x=x, indices=i), mb.gather_along_axis(x=x, indices=np.int32(ints(2, 4, 2, hi=3)), axis=0), mb.gather(x=x, indices=np.int32([[0, 1], [2, 3], [1, 1]]), axis=1, batch_dims=1), mb.gather_nd(x=x, indices=np.int32([[[0, 1]], [[2, 0]], [[1, 1]]]), batch_dims=1)))
def scatters(x, u):
    r = []
    for m in 'update add sub mul div max min'.split(): r.append(mb.scatter(data=x, indices=np.int32([2, 0]), updates=u, axis=0, mode=m))
    r.append(mb.scatter_nd(data=x, indices=np.int32([[0, 1], [2, 3]]), updates=mb.slice_by_size(x=u, begin=[0, 0, 0], size=[1, 2, 2]) if False else np.float32([[1, 2], [3, 4]]), mode='add'))
    r.append(mb.scatter_along_axis(data=x, indices=np.int32(ints(1, 4, 2, hi=3)), updates=np.float32(real(1, 4, 2)), axis=0, mode='update'))
    return tuple(r)
case('scatters', dict(x=real(3, 4, 2), u=np.where(np.abs(real(2, 4, 2)) < .2, 1, 2).astype(np.float32)), scatters)
case('made', dict(x=ints(3, hi=4), y=np.float32([[0, 1.5, 0], [2, 0, 3]])), lambda x, y: (mb.one_hot(indices=x, one_hot_vector_size=4), mb.one_hot(indices=x, one_hot_vector_size=4, axis=0, on_value=5, off_value=-1), mb.range_1d(start=1, end=mb.gather(x=mb.add(x=x, y=4), indices=np.int32(0)), step=2), mb.fill(shape=mb.concat(values=(mb.slice_by_size(x=mb.add(x=x, y=1), begin=[0], size=[1]), np.int32([2])), axis=0), value=1.5), mb.shape(x=y), mb.non_zero(x=y), mb.fill_like(ref_tensor=y, value=2.)))
def nms(b, s): return mb.non_maximum_suppression(boxes=b, scores=s, iou_threshold=.3, max_boxes=4, per_class_suppression=False)
BX = np.float32([[[1, 1, 2, 2], [1.2, 1, 2, 2], [4, 4, 1, 1], [4.1, 4, 1, 1.2], [8, 1, 3, 1]]])
case('suppress1', dict(b=BX, s=np.float32([[[.9, .1], [.8, .3], [.2, .7], [.6, .1], [.05, .1]]])), lambda b, s: mb.non_maximum_suppression(boxes=b, scores=s, iou_threshold=.3, score_threshold=.15, max_boxes=4, per_class_suppression=False), target=ct.target.iOS15)
case('suppress2', dict(b=BX, s=np.float32([[[.9, .1], [.8, .3], [.2, .7], [.6, .1], [.05, .1]]])), lambda b, s: mb.non_maximum_suppression(boxes=b, scores=s, iou_threshold=.3, score_threshold=.15, max_boxes=4, per_class_suppression=True), target=ct.target.iOS15)
IM = real(1, 2, 3, 4)
MODES = 'STRICT_ALIGN_CORNERS ALIGN_CORNERS DEFAULT OFFSET_CORNERS UNALIGN_CORNERS'.split()
case('resize1', dict(x=IM), lambda x: tuple(mb.resize_bilinear(x=x, target_size_height=5, target_size_width=7, sampling_mode=m) for m in MODES) + (mb.resize_nearest_neighbor(x=x, target_size_height=5, target_size_width=7), mb.resize_bilinear(x=x, target_size_height=2, target_size_width=3, sampling_mode='UNALIGN_CORNERS')), target=ct.target.iOS16)
case('resize2', dict(x=IM), lambda x: (mb.upsample_bilinear(x=x, scale_factor_height=2, scale_factor_width=3, align_corners=True), mb.upsample_bilinear(x=x, scale_factor_height=2, scale_factor_width=3, align_corners=False), mb.upsample_bilinear(x=x, scale_factor_height=1.5, scale_factor_width=2.5, align_corners=False), mb.upsample_nearest_neighbor(x=x, scale_factor_height=2, scale_factor_width=3)), target=ct.target.iOS16)
case('resize3', dict(x=IM), lambda x: tuple(mb.resize(x=x, shape=[5, 7], resized_dims=np.uint32(2), interpolation_mode=i, sampling_mode=m) for i, m in [('LINEAR', m) for m in MODES] + [('NEAREST_NEIGHBOR', 'DEFAULT')]))
case('crops1', dict(x=real(1, 2, 6, 6)), lambda x: (mb.crop(x=x, crop_height=[1, 2], crop_width=[0, 1]),) + tuple(mb.crop_resize(x=x, roi=np.float32([[[[[0]], [[1]], [[1]], [[4]], [[3]]]]]).reshape(1, 1, 5, 1, 1), target_height=3, target_width=4, sampling_mode=m) for m in MODES), target=ct.target.iOS16)
case('crops2', dict(x=real(1, 2, 6, 6)), lambda x: (mb.crop_resize(x=x, boxes=np.float32([[.1, .2, .8, .9], [0, 0, 1, 1]]), box_indices=np.int32([0, 0]), target_height=3, target_width=4, normalized_coordinates=True), mb.crop_resize(x=x, boxes=np.float32([[1, 0, 5, 3]]), box_indices=np.int32([0]), target_height=4, target_width=2, box_coordinate_mode='CORNERS_WIDTH_FIRST', sampling_mode='ALIGN_CORNERS'), mb.crop_resize(x=x, boxes=np.float32([[3, 2, 4, 2]]), box_indices=np.int32([0]), target_height=2, target_width=2, box_coordinate_mode='CENTER_SIZE_HEIGHT_FIRST', pad_value=9.)))
CO = np.float32(real(1, 3, 2, 2, lo=-1.2, hi=1.2))
case('resamples', dict(x=real(1, 2, 4, 4), c=CO), lambda x, c: tuple(mb.resample(x=x, coordinates=c, sampling_mode=s, padding_mode=p, padding_value=.5, coordinates_mode='normalized_minus_one_to_one', align_corners=a) for s, p, a in (('bilinear', 'constant', True), ('bilinear', 'constant', False), ('bilinear', 'border', True), ('bilinear', 'reflection', False), ('bilinear', 'symmetric', True), ('nearest', 'border', False), ('nearest', 'constant', True))) + (mb.affine(x=x, transform_matrix=np.float32([[1, .2, .1, -.1, .9, 0]]), output_height=3, output_width=3, sampling_mode='bilinear', padding_mode='constant', padding_value=0., coordinates_mode='normalized_minus_one_to_one', align_corners=True),))
S = real(5, 2, 3)
def recurrent(x):
    h, c = np.zeros((2, 4), np.float32), np.zeros((2, 4), np.float32)
    wi, wh, b = real(16, 3), real(16, 4), real(16)
    r = list(mb.lstm(x=x, initial_h=h, initial_c=c, weight_ih=wi, weight_hh=wh, bias=b, output_sequence=True))
    r += list(mb.lstm(x=x, initial_h=real(2, 4), initial_c=real(2, 4), weight_ih=wi, weight_hh=wh, bias=b, output_sequence=True, direction='reverse'))
    r += list(mb.lstm(x=x, initial_h=np.zeros((2, 8), np.float32), initial_c=np.zeros((2, 8), np.float32), weight_ih=wi, weight_hh=wh, bias=b, weight_ih_back=real(16, 3), weight_hh_back=real(16, 4), bias_back=real(16), output_sequence=True, direction='bidirectional'))
    r += list(mb.lstm(x=x, initial_h=h, initial_c=c, weight_ih=wi, weight_hh=wh, peephole=real(12), recurrent_activation='hard_sigmoid' if False else 'sigmoid', activation='relu', output_sequence=False, clip=1.))
    return tuple(r)
case('lstm', dict(x=S), recurrent)
def others(x):
    h = real(2, 4); r = []
    for d in ('forward', 'reverse'): r += list(mb.gru(x=x, initial_h=h, weight_ih=real(12, 3), weight_hh=real(12, 4), bias=real(12), output_sequence=True, direction=d)) + list(mb.rnn(x=x, initial_h=h, weight_ih=real(4, 3), weight_hh=real(4, 4), bias=real(4), output_sequence=True, direction=d))
    r += list(mb.rnn(x=x, initial_h=h, weight_ih=real(4, 3), weight_hh=real(4, 4), activation='relu'))
    return tuple(r)
case('gru', dict(x=S), others)
def flow(x, n):
    p = mb.greater(x=mb.reduce_sum(x=x), y=0.)
    a = mb.cond(pred=p, _true_fn=lambda: mb.add(x=x, y=1.), _false_fn=lambda: mb.sub(x=x, y=1.))
    k = mb.squeeze(x=n)
    b = mb.while_loop(_cond=lambda i, v: mb.less(x=i, y=k), _body=lambda i, v: (mb.add(x=i, y=1), mb.mul(x=v, y=1.5)), loop_vars=(0, x))
    ls = mb.make_list(init_length=3, dtype='fp32', elem_shape=(2, 3))
    c = mb.while_loop(_cond=lambda i, l: mb.less(x=i, y=3), _body=lambda i, l: (mb.add(x=i, y=1), mb.list_write(ls=l, index=i, value=mb.mul(x=x, y=mb.cast(x=i, dtype='fp32')))), loop_vars=(0, ls))
    return a, b[0], b[1], mb.list_gather(ls=c[1], indices=np.int32([2, 0])), mb.list_read(ls=c[1], index=1)
case('flow', dict(x=real(2, 3), n=np.int32([4])), flow)
case('attention', dict(q=real(1, 2, 3, 4), k=real(1, 2, 5, 4), v=real(1, 2, 5, 4)), lambda q, k, v: (mb.scaled_dot_product_attention(query=q, key=k, value=v), mb.slice_update(x=k, update=mb.slice_by_size(x=v, begin=[0, 0, 0, 0], size=[1, 2, 2, 4]), begin=[0, 0, 1, 0], end=[1, 2, 3, 4])), target=ct.target.iOS18)
def packed(x):
    a = mb.constexpr_affine_dequantize(quantized_data=np.int8(ints(4, 3, lo=-90, hi=90)), zero_point=np.int8(3), scale=np.float32(.02), axis=0)
    b = mb.constexpr_lut_to_dense(indices=np.uint8([0b11100100, 0b00011011, 0b10110001]), lut=np.float32([-1, -.5, .5, 1]), shape=np.uint32([4, 3]))
    c = mb.constexpr_sparse_to_dense(nonzero_data=np.float32([1, 2, 3, 4]), mask=np.uint8([0b01010001, 0b00000010]), shape=np.uint32([4, 3]))
    return tuple(mb.linear(x=x, weight=w) for w in (a, b, c))
case('packed1', dict(x=real(2, 3)), packed, target=ct.target.iOS16)
def packed2(x):
    d = mb.constexpr_blockwise_shift_scale(data=np.int8(ints(4, 6, lo=-90, hi=90)), scale=np.float32(np.abs(real(4, 2)) / 50), offset=np.int8(ints(4, 2, lo=-3, hi=3)))
    e = mb.constexpr_blockwise_shift_scale(data=ints(4, 6, lo=-7, hi=7).astype(types.np_int4_dtype), scale=np.float32(np.abs(real(4, 1)) / 5))
    f = mb.constexpr_lut_to_dense(indices=ints(4, 6, lo=0, hi=4).astype(types.np_uint2_dtype), lut=np.float32(real(2, 1, 4, 1)))
    return tuple(mb.linear(x=x, weight=w) for w in (d, e, f))
case('packed2', dict(x=real(2, 6)), packed2, target=ct.target.iOS18)
def net(x):
    v = mb.relu(x=mb.conv(x=x, weight=real(8, 3, 3, 3), bias=real(8), pad_type='same', strides=[2, 2]))
    v = mb.max_pool(x=v, kernel_sizes=[2, 2], strides=[2, 2], pad_type='valid')
    v = mb.reshape(x=v, shape=[1, -1]); return mb.softmax(x=mb.linear(x=v, weight=real(3, 32) / 5, bias=real(3)), axis=-1, name='odds')
case('half', dict(x=real(1, 3, 8, 8)), net, target=ct.target.iOS16, precision=ct.precision.FLOAT16)

from PIL import Image
def picture(w, h): return Image.fromarray(np.uint8([[[x * 23 % 256, y * 31 % 256, (x * y * 7) % 256] for x in range(w)] for y in range(h)]))
def classes():
    @mb.program(input_specs=[mb.TensorSpec(shape=(1, 3, 8, 8))], opset_version=ct.target.iOS16)
    def prog(image): return net(image)
    m = ct.convert(prog, convert_to='mlprogram', minimum_deployment_target=ct.target.iOS16, compute_units=ct.ComputeUnit.CPU_ONLY, inputs=[ct.ImageType(name='image', shape=(1, 3, 8, 8), scale=1 / 127.5, bias=[-1, -1, -.5], color_layout=ct.colorlayout.RGB)], classifier_config=ct.ClassifierConfig(['cat', 'dog', 'bird']))
    m.short_description = 'What animal it is.'; m.author = 'bloody'; m.version = '2'; m.user_defined_metadata['made'] = 'here'
    compile_(m, 'classes'); write('classes', {'image': np.float32([8, 8])}, m.predict({'image': picture(8, 8)}))
attempt('classes', classes)
def painted():
    @mb.program(input_specs=[mb.TensorSpec(shape=(1, 3, 6, 6))], opset_version=ct.target.iOS16)
    def prog(image): return mb.sub(x=255., y=image, name='negative')
    prog.functions['main'].set_output_types([ct.ImageType(name='negative', color_layout=ct.colorlayout.RGB)])
    m = ct.convert(prog, convert_to='mlprogram', minimum_deployment_target=ct.target.iOS16, compute_units=ct.ComputeUnit.CPU_ONLY, inputs=[ct.ImageType(name='image', shape=(1, 3, 6, 6), color_layout=ct.colorlayout.BGR)])
    compile_(m, 'painted'); r = m.predict({'image': picture(6, 6)})
    write('painted', {'image': np.float32([6, 6])}, {'negative': np.asarray(r['negative'].convert('RGB')).astype(np.float32)})
attempt('painted', painted)
def flexible():
    s = get_new_symbol()
    @mb.program(input_specs=[mb.TensorSpec(shape=(1, s, 4))], opset_version=ct.target.iOS16)
    def prog(x): return mb.reduce_mean(x=mb.linear(x=x, weight=real(3, 4)), axes=[1], name='y'), mb.concat(values=(x, x), axis=1, name='z')
    m = ct.convert(prog, convert_to='mlprogram', minimum_deployment_target=ct.target.iOS16, compute_precision=ct.precision.FLOAT32, compute_units=ct.ComputeUnit.CPU_ONLY, inputs=[ct.TensorType(name='x', shape=(1, ct.RangeDim(1, 9, default=2), 4))])
    compile_(m, 'flexible'); g = {'x': real(1, 5, 4)}; write('flexible', g, m.predict(g))
attempt('flexible', flexible)
def states():
    @mb.program(input_specs=[mb.TensorSpec(shape=(1, 2)), mb.StateTensorSpec(shape=(1, 2), dtype=types.fp16)], opset_version=ct.target.iOS18)
    def prog(x, sum):
        v = mb.add(x=mb.read_state(input=sum), y=mb.cast(x=x, dtype='fp16')); w = mb.coreml_update_state(state=sum, value=v)
        return mb.mul(x=w, y=np.float16(2), name='y')
    m = ct.convert(prog, convert_to='mlprogram', minimum_deployment_target=ct.target.iOS18, compute_units=ct.ComputeUnit.CPU_ONLY)
    compile_(m, 'states'); st = m.make_state(); g = {'x': np.float32([[1, 2]])}; m.predict(g, state=st); write('states', g, m.predict(g, state=st))
attempt('states', states)

# ---- the older kind: neural networks of layers, trees, lines ----
def layers(name, given, outs, build, classes=None):
    def go():
        b = NeuralNetworkBuilder([(k, datatypes.Array(*v.shape)) for k, v in given.items()], [(o, None) for o in outs], disable_rank5_shape_mapping=True, mode='classifier' if classes else None)
        build(b)
        if classes: b.set_class_labels(classes, predicted_feature_name='label', prediction_blob=outs[0])
        m = ct.models.MLModel(b.spec, compute_units=ct.ComputeUnit.CPU_ONLY); compile_(m, name); write(name, given, m.predict(given))
    attempt(name, go)
def old1(b):
    b.add_convolution('c', 3, 5, 3, 3, 1, 1, 'same', 1, real(3, 3, 5, 3).transpose(0, 1, 3, 2), real(5), True, input_name='x', output_name='a')
    b.add_activation('r', 'RELU', 'a', 'b'); b.add_batchnorm('n', 5, real(5), real(5), real(5), np.abs(real(5)) + .5, input_name='b', output_name='d')
    b.add_pooling('p', 2, 2, 2, 2, 'MAX', 'VALID', 'd', 'e'); b.add_pooling('g', 0, 0, 0, 0, 'AVERAGE', 'VALID', 'e', 'f', is_global=True)
    b.add_flatten('fl', 0, 'f', 'h') if False else b.add_flatten_to_2d('fl', 'f', 'h', axis=1)
    b.add_inner_product('i', real(3, 5), real(3), 5, 3, True, 'h', 'j'); b.add_softmax('s', 'j', 'y')
layers('old1', dict(x=real(1, 3, 6, 6)), ['y'], old1, ['one', 'two', 'three'])
def old2(b):
    for i, (n, p) in enumerate([('LEAKYRELU', [.3]), ('SIGMOID', None), ('TANH', None), ('ELU', .5), ('SOFTSIGN', None), ('SOFTPLUS', None), ('LINEAR', [2., 1.]), ('SIGMOID_HARD', [.2, .5]), ('SCALED_TANH', [1.2, .6]), ('THRESHOLDEDRELU', .4)]): b.add_activation('a%d' % i, n, 'x', 'o%d' % i, p)
    b.add_unary('u', 'x', 'u1', 'abs'); b.add_unary('v', 'x', 'u2', 'power', alpha=2.); b.add_expand_dims('x3', 'x', 'x3', [0]); b.add_scale('sc', real(1), real(1), True, 'x3', 's1', [1], [1])
    b.add_elementwise('e', ['x', 'u1'], 'm1', 'MULTIPLY'); b.add_elementwise('f', ['x', 'u1'], 'm2', 'ADD'); b.add_bias('bi', real(1), 'x3', 'b1', [1])
layers('old2', dict(x=real(2, 4)), ['o%d' % i for i in range(10)] + ['u1', 'u2', 's1', 'm1', 'm2', 'b1'], old2)
def old3(b):
    b.add_concat_nd('c', ['x', 'y'], 'c1', 1); b.add_transpose('t', [0, 2, 1], 'x', 't1'); b.add_batched_mat_mul('m', ['x', 't1'], 'm1'); b.add_reduce_sum('r', 'x', 'r1', axes=[-1], keepdims=False) if True else None
    b.add_slice_static('s', 'x', 's1', [0, 1, 0], [1, 3, 4], [1, 1, 2], [False] * 3, [False] * 3); b.add_load_constant_nd('k', 'k1', real(1, 3, 4), [1, 3, 4]); b.add_add_broadcastable('a', ['x', 'k1'], 'a1')
    b.add_softmax_nd('so', 'x', 'so1', 2); b.add_expand_dims('e', 'x', 'e1', [0]); b.add_reshape_static('re', 'x', 're1', [2, 6]); b.add_layer_normalization('ln', 'x', 'ln1', [4], real(4), real(4)); b.add_gather('g', ['x', 'i1'], 'g1', 1) if False else None; b.add_tanh('ta', 'x', 'ta1')
    b.add_embedding_nd('em', 'i', 'em1', 5, 3, real(3, 5))
layers('old3', dict(x=real(1, 3, 4), y=real(1, 2, 4), i=np.float32([[1], [4]])), 'c1 t1 m1 r1 s1 a1 so1 e1 re1 ln1 ta1 em1'.split(), old3)
def old4(b):
    b.add_unilstm('l', [real(4, 3) for _ in range(4)], [real(4, 4) for _ in range(4)], [real(4) for _ in range(4)], 4, 3, ['x', 'h', 'c'], ['o', 'h1', 'c1'], output_all=True) if False else None
    b.add_upsample('u', 2, 2, 'x', 'u1', 'BILINEAR'); b.add_upsample('v', 2, 2, 'x', 'u2', 'NN'); b.add_padding('p', 1, 1, 2, 0, 1., 'x', 'p1'); b.add_reorganize_data('r', 'x', 'r1', 'SPACE_TO_DEPTH', 2); b.add_lrn('n', 'x', 'n1', .2, .7, 3, 1.); b.add_l2_normalize('l2', 'x', 'l1') ; b.add_mvn('mv', 'x', 'mv1')
    b.add_convolution('d', 2, 6, 3, 3, 2, 2, 'valid', 1, real(3, 3, 2, 6), real(6), True, is_deconv=True, input_name='x', output_name='d1')
layers('old4', dict(x=real(1, 2, 4, 4)), 'u1 u2 p1 r1 n1 l1 mv1 d1'.split(), old4)
def trees():
    from coremltools.models.tree_ensemble import TreeEnsembleClassifier, TreeEnsembleRegressor
    r = TreeEnsembleRegressor([('a', datatypes.Double()), ('b', datatypes.Double())], 'y'); r.set_default_prediction_value(.5)
    for t in range(3):
        r.add_branch_node(t, 0, t % 2, .3 * t, 'BranchOnValueLessThanEqual', 1, 2); r.add_leaf_node(t, 1, .1 + t); r.add_branch_node(t, 2, (t + 1) % 2, .5, 'BranchOnValueGreaterThan', 3, 4); r.add_leaf_node(t, 3, -t - .2); r.add_leaf_node(t, 4, .7)
    m = ct.models.MLModel(r.spec, compute_units=ct.ComputeUnit.CPU_ONLY); compile_(m, 'trees'); g = {'a': .4, 'b': .9}; write('trees', g, m.predict(g))
    c = TreeEnsembleClassifier([('a', datatypes.Double()), ('b', datatypes.Double())], ['no', 'yes', 'maybe'], ['label', 'odds']); c.set_default_prediction_value([.1, .2, .3])
    try: c.set_post_evaluation_transform('Classification_SoftMax')
    except Exception: pass
    c.add_branch_node(0, 0, 0, .3, 'BranchOnValueLessThan', 1, 2); c.add_leaf_node(0, 1, {0: .5, 1: .1, 2: .1}); c.add_leaf_node(0, 2, {0: .1, 1: 1.2, 2: .4})
    m = ct.models.MLModel(c.spec, compute_units=ct.ComputeUnit.CPU_ONLY); compile_(m, 'forest'); write('forest', g, m.predict(g))
attempt('trees', trees)
def lines():
    s = ct.proto.Model_pb2.Model(); s.specificationVersion = 1
    f = s.description.input.add(); f.name = 'x'; f.type.multiArrayType.shape.append(3); f.type.multiArrayType.dataType = 65600
    f = s.description.output.add(); f.name = 'y'; f.type.doubleType.MergeFromString(b''); s.description.predictedFeatureName = 'y'
    w = s.glmRegressor.weights.add(); w.value.extend([.5, -1, 2]); s.glmRegressor.offset.append(.25)
    m = ct.models.MLModel(s, compute_units=ct.ComputeUnit.CPU_ONLY); compile_(m, 'line'); g = {'x': np.float64([1, 2, 3])}; write('line', g, m.predict(g))
    s = ct.proto.Model_pb2.Model(); s.specificationVersion = 1
    f = s.description.input.add(); f.name = 'x'; f.type.multiArrayType.shape.append(3); f.type.multiArrayType.dataType = 65600
    f = s.description.output.add(); f.name = 'label'; f.type.stringType.MergeFromString(b''); f = s.description.output.add(); f.name = 'odds'; f.type.dictionaryType.stringKeyType.MergeFromString(b'')
    s.description.predictedFeatureName = 'label'; s.description.predictedProbabilitiesName = 'odds'
    w = s.glmClassifier.weights.add(); w.value.extend([.5, -1, 1]); s.glmClassifier.offset.append(.25); s.glmClassifier.stringClassLabels.vector.extend(['no', 'yes'])
    m = ct.models.MLModel(s, compute_units=ct.ComputeUnit.CPU_ONLY); compile_(m, 'sides'); write('sides', g, m.predict(g))
attempt('lines', lines)
def pipe():
    from coremltools.models.pipeline import PipelineRegressor
    s = ct.proto.Model_pb2.Model(); s.specificationVersion = 1
    for d, n in ((s.description.input, 'x'), (s.description.output, 'z')):
        f = d.add(); f.name = n; f.type.multiArrayType.shape.append(3); f.type.multiArrayType.dataType = 65600
    s.scaler.shiftValue.extend([1, 2, 3]); s.scaler.scaleValue.extend([2, .5, 1])
    r = ct.proto.Model_pb2.Model(); r.specificationVersion = 1
    f = r.description.input.add(); f.name = 'z'; f.type.multiArrayType.shape.append(3); f.type.multiArrayType.dataType = 65600
    f = r.description.output.add(); f.name = 'y'; f.type.doubleType.MergeFromString(b''); r.description.predictedFeatureName = 'y'
    w = r.glmRegressor.weights.add(); w.value.extend([.5, -1, 2]); r.glmRegressor.offset.append(.25)
    p = PipelineRegressor([('x', datatypes.Array(3))], ['y']); p.add_model(s); p.add_model(r)
    m = ct.models.MLModel(p.spec, compute_units=ct.ComputeUnit.CPU_ONLY); compile_(m, 'pipe'); g = {'x': np.float64([1, 2, 3])}; write('pipe', g, m.predict(g))
attempt('pipe', pipe)
