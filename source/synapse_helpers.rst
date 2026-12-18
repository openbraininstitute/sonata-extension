.. _synapse_helpers:

Synapse Helper HOC Files
========================

In NEURON simulators of SONATA circuits (Neurodamus, BlueCelluLab), a *synapse helper* is a HOC template that creates one synapse of a ``chemical`` edge population: a point process of the synapse model, with its parameters set from the edge attributes.
The simulators ship helpers, or equivalent code, for their own models.
A circuit can ship helpers for its own models, in the ``models_dir`` of the edge population, with their MOD files in its ``mechanisms_dir``, and name the model of each synapse in the ``model_template`` of its edge (see :ref:`circuit_synapse_models`).

Choice of the helper
--------------------

For each synapse, the first rule that applies selects the helper:

#. The ``modoverride`` of a :ref:`connection override <connection_overrides>` that selects the connection: the helper ``<modoverride>Helper``, whatever the ``model_template`` and the ``syn_type_id`` of the edge.
   It is looked up first in the ``models_dir`` of the edge population, then among the helpers of the simulator.
#. The ``model_template`` of the edge, if it is ``hoc:<Name>``: the helper ``<Name>Helper``, from the ``models_dir`` of the edge population.
#. The default helper of the simulator for the class of the synapse: excitatory if ``syn_type_id`` >= 100, inhibitory otherwise.

The simulators ship these helpers:

.. table::

   ======================== ======================== ==============================================================
   Helper                   Mechanism                Used for
   ======================== ======================== ==============================================================
   ``AMPANMDAHelper``       ``ProbAMPANMDA_EMS``     Excitatory synapses, by default.
   ``GABAABHelper``         ``ProbGABAAB_EMS``       Inhibitory synapses, by default.
   ``GluSynapseHelper``     ``GluSynapse``           ``modoverride`` ``GluSynapse``; the edges need the plasticity fields (see :doc:`sonata_tech`).
   ``Exp2SynHelper``        ``Exp2Syn`` (NEURON)     ``modoverride`` ``Exp2Syn``; the edges need ``tau1``, ``tau2`` and ``erev``.
   ======================== ======================== ==============================================================

A circuit helper must not reuse these names.

Creation of a synapse
---------------------

For each synapse, the simulator:

#. makes the section of the synapse the currently accessed section;
#. creates the helper, ``new <Name>Helper(tgid, synParams, x, synapseID, baseSeed, spopid, tpopid)``, and takes its public ``synapse`` as the point process;
#. sets ``synapse.conductance`` to the edge ``conductance``, if the mechanism has that variable;
#. connects ``NetCon``\ s to ``synapse``: from the presynaptic cell, and from replay and spontaneous minis when the simulation has them.
   Their weight is the edge ``conductance`` times the ``weight`` of the matching connection overrides.
   The delay from the presynaptic cell is the edge ``delay``, or ``synapse_delay_override``;
#. runs the ``synapse_configure`` statements of the matching connection overrides.

The simulator keeps the helper object until the end of the simulation, so a helper can keep other objects alive in public members.
The simulator applies ``conductance_scale_factor`` (as ``NMDA_ratio`` or ``GABAB_ratio``) only with its default helpers.
Other helpers must apply it themselves if the model has such a ratio.

Helper template
---------------

A helper is a HOC file named ``<Name>Helper.hoc`` that defines the template ``<Name>Helper``.
``<Name>`` is the name of the model, as edges give it in ``model_template`` (``hoc:<Name>``) and connection overrides in ``modoverride``.
It is a HOC identifier: letters, digits and underscores, not starting with a digit. It has no path, so the helper is a file of ``models_dir``.
Its constructor takes:

.. table::

   ========== ============== ==========================================================================
   Argument   Name           Description
   ========== ============== ==========================================================================
   ``$1``     tgid           Gid of the post-synaptic cell in the simulator, plus 1. Use it only to seed random streams.
   ``$o2``    synParams      Parameters of the synapse, see `Parameters`_.
   ``$3``     x              Position of the synapse along the currently accessed section, from 0 to 1.
   ``$4``     synapseID      Id of the synapse, unique for its post-synaptic cell within its edge population.
   ``$5``     baseSeed       ``run.random_seed``. The simulator already uses it as the Random123 global index.
   ``$6``     spopid         Id of the source node population: a 12-bit hash of its name.
   ``$7``     tpopid         Id of the target node population: a 12-bit hash of its name.
   ========== ============== ==========================================================================

The constructor must:

- create the point process at ``x`` on the currently accessed section, as the public objref ``synapse``;
- set the parameters of the point process from ``synParams``, but not the weight: the simulator puts it in the ``NetCon``\ s;
- seed the random streams of the point process, if it has any (see `Random numbers`_);
- set ``synapse.synapseID = synapseID``, if the mechanism has that variable.

A helper can load ``RNGSettings.hoc``, which the simulators provide, and call ``getSynapseSeed()`` on an ``RNGSettings`` object.
It must not depend on any other file of the simulator.

Before the template, a helper can define two global strings named after it:

.. table::

   ======================================= ==========================================================================
   Global                                  Description
   ======================================= ==========================================================================
   ``<Name>Helper_NeededAttributes``       Edge attributes the helper reads in addition to the fields of `Parameters`_, separated by ``;``.
                                           They must be numeric attributes of the edge population, one value per edge.
                                           Each is read from ``/0/dynamics_params/<name>``, else from ``/0/<name>``.
                                           New attributes go in ``/0/dynamics_params``.
                                           They are passed in ``synParams`` under their attribute name.
   ``<Name>Helper_UHillScaleVariables``    Fields to scale with the extracellular calcium like ``U`` (see `Parameters`_), separated by ``;``.
   ======================================= ==========================================================================

Parameters
----------

``synParams`` gives attribute access to these fields, and to those listed in ``<Name>Helper_NeededAttributes``:

.. table::

   ========================= ================================ ==========================================================
   Field                     Edge attribute                   Notes
   ========================= ================================ ==========================================================
   ``weight``                ``conductance``                  In nS.
   ``U``                     ``u_syn``                        Scaled with ``extracellular_calcium`` (see :ref:`conditions`) when the edges have ``u_hill_coefficient``.
   ``D``                     ``depression_time``              In ms.
   ``F``                     ``facilitation_time``            In ms.
   ``DTC``                   ``decay_time``                   In ms.
   ``nrrp``                  ``n_rrp_vesicles``
   ``synType``               ``syn_type_id``
   ``conductance_ratio``     ``conductance_scale_factor``     -1 if the edges do not have it.
   ``u_hill_coefficient``    ``u_hill_coefficient``           0 if the edges do not have it.
   ``delay``                 ``delay``                        In ms, rounded to the time step.
   ========================= ================================ ==========================================================

When the edge population leaves out the Tsodyks-Markram fields (see :ref:`circuit_synapse_models`), ``U``, ``D``, ``F``, ``DTC`` and ``nrrp`` are -1.

``synParams`` also has fields internal to the simulator (``sgid``, ``isec``, ``ipt``, ``offset``, ``location``, ``maskValue``).
Helpers should not use them: the position of the synapse is ``x``.

Requirements on the mechanism
-----------------------------

.. table::

   ========================================== =======================================================================
   Needed for                                 What the MOD file needs
   ========================================== =======================================================================
   All synapses                               A ``POINT_PROCESS`` with a ``NET_RECEIVE`` block whose first argument is the ``NetCon`` weight.
                                              The weight is the edge ``conductance``, in nS: the default models convert it with ``gmax = 0.001 (uS)``, while NEURON's ``Exp2Syn`` reads it in µS.
   Spontaneous minis and synapse reports      ``RANGE synapseID``, set by the helper.
                                              Synapse reports also set ``selected_for_report``, if the mechanism has it.
   Telling the inputs apart                   ``GLOBAL nc_type_param``: the index of the ``NET_RECEIVE`` argument where the simulator writes the type of each ``NetCon``.
                                              The types are 0 for the presynaptic cell, 1 for spontaneous minis, 2 for replay and 10 for neuromodulation.
   Delayed connection overrides               ``RANGE conductance`` and ``PROCEDURE setup_delay_vecs()``, as in ``ProbAMPANMDA_EMS.mod``.
   CoreNEURON                                 A MOD file that compiles for CoreNEURON: ``THREADSAFE``, C code in ``VERBATIM`` blocks guarded for CoreNEURON, and random streams CoreNEURON can restore (see `Random numbers`_).
   ========================================== =======================================================================

Neuromodulatory projections act on existing synapses through ``NET_RECEIVE``; only mechanisms written for them support them.

Random numbers
--------------

A stochastic mechanism draws from Random123 streams that the helper seeds from ids of the synapse.
This gives every synapse its own streams, and the same ones in every run.
The default helpers use, for the first stream, the ids ``(tgid + 250, synapseID + 100, spopid * 65536 + tpopid + getSynapseSeed() + 300)``.
A helper can use the same ids for its first stream, and must change them for any other stream, for example the constant 300.

The mechanism can implement its streams in two ways:

- a ``setRNG(id1, id2, id3)`` procedure using ``nrnran123`` in ``VERBATIM`` blocks, as ``ProbAMPANMDA_EMS.mod`` does.
  This needs a ``BBCOREPOINTER`` with ``bbcore_write`` and ``bbcore_read`` functions for CoreNEURON, a ``bbsavestate`` function for save and restore, and a ``clearRNG`` procedure, which the simulator calls when it deletes the synapse;
- an NMODL ``RANDOM`` variable (NEURON 9 and later), which needs no C code.
  The helper sets its ids with ``synapse.<variable>.set_ids(id1, id2, id3)``.

Example
-------

:download:`ExampleSynHelper.hoc <examples/ExampleSynHelper.hoc>` is the helper of :download:`ExampleSyn.mod <examples/ExampleSyn.mod>`, a deterministic dual-exponential synapse with Tsodyks-Markram short-term plasticity.
Besides the standard fields, it reads two edge attributes, ``rise_time`` and ``reversal_potential``.
A circuit ships the helper in ``models_dir`` and the MOD file in ``mechanisms_dir``, the two attributes in ``/0/dynamics_params``, and its edges select the model with the ``model_template`` ``hoc:ExampleSyn``.
To write the helper of another mechanism, copy it and change the lines marked ``MODEL``.

.. literalinclude:: examples/ExampleSynHelper.hoc
   :language: none

.. literalinclude:: examples/ExampleSyn.mod
   :language: none

Limits
------

- Helpers create the synapses of ``chemical`` edge populations, and of ``Exp2Syn_synapse`` populations through ``modoverride`` ``Exp2Syn``.
  The simulator creates the other edge types itself.
- A synapse driven by the presynaptic membrane potential rather than by spikes, such as a graded synapse, cannot be created by a helper: the simulator has to transfer the presynaptic potential.
- Template and mechanism names are global in NEURON: populations can each ship a copy of a helper, but the copies must be identical.
- Extra edge attributes are datasets of the whole edge population: edges of other models hold filler values.
