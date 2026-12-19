"""GIO: learned geometric proposals + continuous energy relaxation, no tokens.

Scope: ordered 2D point correspondences, one global similarity transform.
This is NOT a general reasoner, an EGNN, or a new mathematical algorithm.
"""
import math
import torch
from torch import nn
from torch.nn import functional as F


def rotation(theta):
    c, s = theta.cos(), theta.sin()
    return torch.stack((c, -s, s, c), -1).reshape(*theta.shape, 2, 2)


def normalize(x):
    center = x.mean(-2, keepdim=True)
    z = x - center
    radius = z.square().sum(-1).mean(-1).sqrt().clamp_min(1e-12)
    return z / radius[..., None, None], center, radius


def relation_features(x, y):
    # Joint permutation invariant; separate point permutation is NOT supported.
    return (x.transpose(-1, -2) @ y / x.shape[-2]).flatten(-2)


class GeometricProposal(nn.Module):
    """Learns rotation proposals from relational cross moments, not language."""
    def __init__(self, width=48):
        super().__init__()
        self.net = nn.Sequential(nn.Linear(4, width), nn.SiLU(),
                                 nn.Linear(width, width), nn.SiLU(),
                                 nn.Linear(width, 2))

    def forward(self, x, y):
        return F.normalize(self.net(relation_features(x, y)), dim=-1, eps=1e-8)


def synthetic(batch, points, generator, scale_range=(-0.7, 0.7), offset=3., dtype=torch.float32, return_truth=False):
    x = torch.randn(batch, points, 2, generator=generator, dtype=dtype)
    # Non-isotropic shapes prevent reliance on regular polygons.
    x[..., 0] *= torch.rand(batch, 1, generator=generator, dtype=dtype) * 2 + .25
    angle = (torch.rand(batch, generator=generator, dtype=dtype) * 2 - 1) * math.pi
    reflect = torch.randint(0, 2, (batch,), generator=generator).bool()
    f = torch.eye(2, dtype=dtype).repeat(batch, 1, 1)
    f[:, 0, 0] = torch.where(reflect, -1., 1.)
    lo, hi = scale_range
    scale = (lo + (hi-lo)*torch.rand(batch, generator=generator, dtype=dtype)).exp()
    matrix = scale[:, None, None] * (rotation(angle) @ f)
    shift = torch.randn(batch, 1, 2, generator=generator, dtype=dtype) * offset
    y = x @ matrix.transpose(-1, -2) + shift
    if return_truth:
        return x, y, matrix, shift
    return x, y, angle, reflect


def propose(model, x, y, steps=64, random_init=False, generator=None):
    """Batched energy descent over two components of O(2).

    Scale/centroids are analytical inductive biases. Only rotation proposal is
    learned. Both reflection branches are relaxed in parallel, then compared.
    """
    xn, cx, rx = normalize(x)
    yn, cy, ry = normalize(y)
    b, n, _ = xn.shape
    reflection = torch.eye(2, dtype=x.dtype, device=x.device).repeat(2, 1, 1)
    reflection[1, 0, 0] = -1
    source = torch.einsum('bnj,kij->bkni', xn, reflection).reshape(b*2, n, 2)
    target = yn[:, None].expand(-1, 2, -1, -1).reshape(b*2, n, 2)
    with torch.no_grad():
        if random_init:
            theta = torch.rand(b*2, generator=generator, dtype=x.dtype,
                               device=x.device) * (2*math.pi) - math.pi
        else:
            uv = model(source.float(), target.float()).to(x.dtype)
            theta = torch.atan2(uv[:, 1], uv[:, 0])
    for _ in range(steps):
        with torch.enable_grad():
            theta = theta.detach().requires_grad_(True)
            predicted = source @ rotation(theta).transpose(-1, -2)
            energy = (predicted-target).square().sum(-1).mean(-1)
            gradient, = torch.autograd.grad(energy.sum(), theta)
        theta = (theta - .25*gradient).detach()
    with torch.no_grad():
        r = rotation(theta).reshape(b, 2, 2, 2)
        candidates = (ry/rx)[:, None, None, None] * (r @ reflection)
        shifts = cy[:, None] - cx[:, None] @ candidates.transpose(-1, -2)
        predictions = x[:, None] @ candidates.transpose(-1, -2) + shifts
        residuals = ((predictions-y[:, None]).square().sum(-1).mean(-1)).sqrt()/ry[:, None]
        best = residuals.argmin(-1)
        idx = torch.arange(b, device=x.device)
        return candidates[idx, best], shifts[idx, best], residuals[idx, best]


def procrustes(x, y):
    """Strong nonlearned baseline: least-squares similarity, reflection allowed."""
    xc, cx, rx = normalize(x)
    yc, cy, ry = normalize(y)
    u, singular, vh = torch.linalg.svd(xc.transpose(-1, -2) @ yc)
    q = u @ vh  # row-vector convention
    factor = singular.sum(-1) / x.shape[-2]
    matrix = ((ry/rx)*factor)[..., None, None] * q.transpose(-1, -2)
    shift = cy - cx @ matrix.transpose(-1, -2)
    residual = ((x @ matrix.transpose(-1, -2)+shift-y).square().sum(-1).mean(-1)).sqrt()/ry
    return matrix, shift, residual


def points(value):
    try:
        x = torch.tensor(value, dtype=torch.float64)
    except (ValueError, TypeError, RuntimeError) as exc:
        raise ValueError('좌표는 [[x,y], ...] 형식이어야 합니다.') from exc
    if x.ndim != 2 or x.shape[-1] != 2 or not 1 <= len(x) <= 2048:
        raise ValueError('점은 1~2048개인 2차원 좌표 목록이어야 합니다.')
    if not torch.isfinite(x).all() or x.abs().max() > 1e6:
        raise ValueError('좌표는 유한한 수이며 절댓값이 1e6 이하여야 합니다.')
    return x


def verify(x, y, matrix, shift, tolerance=1e-5):
    """Independent numerical consistency check, not a universal truth oracle."""
    predicted = x @ matrix.T + shift
    centered = y-y.mean(0)
    scale = centered.square().sum(-1).mean().sqrt().clamp_min(1e-12)
    max_error = (predicted-y).norm(dim=-1).max()/scale
    gram = matrix.T @ matrix
    expected = torch.eye(2, dtype=matrix.dtype) * gram.trace()/2
    defect = (gram-expected).abs().max()/gram.abs().max().clamp_min(1e-12)
    finite = torch.isfinite(predicted).all() and torch.isfinite(matrix).all()
    return {'passed': bool(finite and max_error <= tolerance and defect <= tolerance),
            'relative_max_error': float(max_error), 'similarity_defect': float(defect),
            'tolerance': tolerance}


def solve_analogy(model, a, b, c, steps=64):
    a, b, c = points(a), points(b), points(c)
    if a.shape != b.shape:
        raise ValueError('A와 B는 점 개수가 같아야 하며 같은 순서로 대응해야 합니다.')
    for cloud in (a, b):
        z, _, _ = normalize(cloud)
        if len(cloud) < 3 or torch.linalg.svdvals(z)[-1] < 1e-4:
            return {'status': 'abstained', 'answer': '모르겠습니다. 반사 여부까지 식별하려면 일직선 위에 있지 않은 대응점 3개 이상이 필요합니다.'}
    matrix, shift, _ = propose(model, a[None], b[None], steps)
    matrix, shift = matrix[0], shift[0]
    check = verify(a, b, matrix, shift)
    if not check['passed']:
        return {'status': 'abstained', 'answer': '검증을 통과하지 못했습니다. 하나의 닮음변환이 아니거나 탐색이 실패했습니다.', 'verification': check}
    d = c @ matrix.T + shift
    return {'status': 'verified_under_assumptions',
            'answer': '대응점에 맞는 닮음변환을 찾았습니다. C에도 같은 변환이 적용된다는 가정 아래의 답입니다.',
            'points': d.tolist(), 'matrix': matrix.tolist(), 'translation': shift[0].tolist(),
            'reflection': bool(torch.linalg.det(matrix) < 0), 'verification': check,
            'assumptions': ['2차원 유클리드 공간', 'A와 B의 점 순서가 대응', '하나의 전역 닮음변환', 'C에도 같은 변환 적용']}
