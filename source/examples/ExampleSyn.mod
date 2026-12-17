COMMENT
ExampleSyn: deterministic dual-exponential conductance synapse with
Tsodyks-Markram short-term plasticity.

Example mechanism for circuit-provided synapse models. It implements the
parts of the synapse interface the simulator uses:
  - NET_RECEIVE takes the NetCon weight first. The simulator sets it to the
    edge `conductance` (nS) times the connection weight factor; gmax converts
    it to uS.
  - RANGE synapseID: used to seed spontaneous minis and to index synapse reports.
  - RANGE selected_for_report: set by the simulator on reported synapses.
  - RANGE conductance: set by the simulator to the edge conductance.
  - GLOBAL nc_type_param: index of the NET_RECEIVE argument in which the
    simulator writes the event type (0 presynaptic spike, 1 spontaneous mini,
    2 replay, 10 neuromodulation). Optional.
It does not implement setup_delay_vecs, so it cannot be used with delayed
connection_overrides, and it has no random numbers.
ENDCOMMENT

NEURON {
    THREADSAFE
    POINT_PROCESS ExampleSyn
    RANGE tau_r, tau_d, e, Use, Dep, Fac, u0
    RANGE g, i
    RANGE synapseID, selected_for_report, conductance
    GLOBAL nc_type_param
    NONSPECIFIC_CURRENT i
}

UNITS {
    (nA) = (nanoamp)
    (mV) = (millivolt)
    (uS) = (microsiemens)
}

PARAMETER {
    tau_r = 0.2 (ms)          : rise time constant
    tau_d = 1.7 (ms)          : decay time constant
    e = 0 (mV)                : reversal potential
    Use = 0.5 (1)             : utilization of synaptic efficacy
    Dep = 100 (ms)            : recovery from depression time constant
    Fac = 10 (ms)             : facilitation time constant
    u0 = 0 (1)                : initial facilitation variable
    gmax = 0.001 (uS)         : converts the NetCon weight from nS to uS
    synapseID = 0
    selected_for_report = 0
    conductance = 0.0
    nc_type_param = 4         : NET_RECEIVE argument holding the event type
}

ASSIGNED {
    v (mV)
    i (nA)
    g (uS)
    factor
}

STATE {
    A (1)
    B (1)
}

INITIAL {
    LOCAL tp
    if (tau_r / tau_d > 0.9999) {
        tau_r = 0.9999 * tau_d
    }
    A = 0
    B = 0
    tp = (tau_r * tau_d) / (tau_d - tau_r) * log(tau_d / tau_r)
    factor = 1 / (-exp(-tp / tau_r) + exp(-tp / tau_d))
}

BREAKPOINT {
    SOLVE state METHOD cnexp
    g = gmax * (B - A)
    i = g * (v - e)
}

DERIVATIVE state {
    A' = -A / tau_r
    B' = -B / tau_d
}

NET_RECEIVE (weight, R, u, tsyn (ms), nc_type) {
    LOCAL release
    INITIAL {
        R = 1
        u = u0
        tsyn = t
    }
    if (Fac > 0) {
        u = u * exp(-(t - tsyn) / Fac) : facilitation decays
        u = u + Use * (1 - u)          : and increases with the spike
    } else {
        u = Use
    }
    R = 1 - (1 - R) * exp(-(t - tsyn) / Dep) : resources recover
    release = u * R
    R = R - release
    tsyn = t
    A = A + weight * release * factor
    B = B + weight * release * factor
}
