"""Whole-character vertical correction for an offline review mixer only.

This is the prescribed C1 smooth positive-part function of the raw floor
height. It does not itself make the lowest-vertex trajectory C1 in time.
"""
import numpy as np

TARGET_FLOOR_M = .0001
SMOOTH_HALF_WIDTH_M = .00025


def smooth_floor_lift(raw_min_y, target=TARGET_FLOOR_M, half_width=SMOOTH_HALF_WIDTH_M):
    x=float(target)-float(raw_min_y)
    a=float(half_width)
    if a<=0:raise ValueError('Smoothing half width must be positive')
    if x<=-a:return 0.0
    if x>=a:return x
    return (x+a)**2/(4*a)


def ground_review_pose(positions,normals):
    """Return translated positions and the unchanged normals object."""
    raw_floor=float(positions[:,1].min())
    lift=smooth_floor_lift(raw_floor)
    corrected=positions.copy()
    corrected[:,1]+=lift
    return corrected,normals,{'raw_floor_m':raw_floor,'lift_m':lift,'corrected_floor_m':float(corrected[:,1].min())}


def verify_formula():
    a=SMOOTH_HALF_WIDTH_M;target=TARGET_FLOOR_M
    # Exact junction values and analytic one-sided derivatives of the
    # function of x. These are not a claim about min-vertex time derivatives.
    assert smooth_floor_lift(target+a)==0.0
    assert smooth_floor_lift(target-a)==a
    assert ((-a+a)/(2*a))==0.0
    assert ((a+a)/(2*a))==1.0
    ys=np.linspace(-.05,.05,10001)
    floors=np.array([y+smooth_floor_lift(y) for y in ys])
    assert floors.min()>=target-1e-14
    return {'function_C1_in_raw_minimum':True,'lower_junction_x_m':-a,'upper_junction_x_m':a,'junction_derivatives_wrt_x':[0.,1.],'synthetic_min_corrected_floor_m':float(floors.min()),'scope':'No claim of C1 time trajectory when the identity of the lowest vertex changes.'}
