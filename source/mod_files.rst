MOD Files and Mechanisms
========================

NEURON simulations rely on **NMODL** (NEURON Model Description Language) files,
commonly referred to as **MOD files**, to define custom membrane mechanisms such
as ion channels, synapses, and point-process models.
In the SONATA ecosystem these files are compiled into shared libraries
(usually via ``nrnivmodl``) before the simulation starts.

Mechanism Types
---------------

The following categories of mechanisms are typically implemented as MOD files:

- **Ion channels** — voltage-gated or ligand-gated channels (e.g. ``Na``,
  ``K``, ``Ca``) inserted into sections via the HOC template or internal
  model-loading logic.
- **Synapses** — chemical synapse models (e.g. ``ExpSyn``, ``ProbAMPANMDA``,
  ``GluSynapse``) instantiated as point processes on dendritic or somatic
  segments.
- **Gap junctions** — electrical synapse models that use ``POINTER``
  variables to couple the membrane potential of two cells.
- **Current / clamp sources** — stimulus mechanisms such as ``IClamp``,
  ``SEClamp``, or custom current sources.
- **Reports / utility mechanisms** — auxiliary mechanisms for recording
  variables or performing arithmetic (e.g. ``ALU``, ``SonataReport``).

.. note::
  
   The SONATA circuit folder only contains the MOD files for ion channels, synapses, and gap junctions. The Current / clamp sources and Reports / utility mechanisms are not included in the circuit folder and added by simulator during simulation setup.
   The standard NEURON built-in mechanisms mentioned below such as ``ExpSyn``, ``Exp2Syn``, ``IntFire1``, ``IntFire2``, ``IntFire4``, ``IClamp`` and ``SEClamp`` are available by default via NEURON simulator (used by both BlueCelluLab and Neurodamus), and do not require MOD files in the circuits MOD directory.

Standard NEURON Mechanisms
--------------------------

In addition to custom MOD files, standard NEURON built-in mechanisms are
valid and may be referenced directly by name:

- ``ExpSyn`` — exponential synapse
- ``Exp2Syn`` — double-exponential synapse
- ``IntFire1``, ``IntFire2``, ``IntFire4`` — integrate-and-fire point neurons
- ``IClamp`` — current clamp
- ``SEClamp`` — single-electrode voltage clamp

Custom mechanisms must follow the same naming conventions as their MOD file
``SUFFIX`` or ``POINT_PROCESS`` declarations.

Specifying MOD Files in the Circuit Config
------------------------------------------

The path to the directory containing MOD files is declared in the
``circuit_config.json`` or ``simulation_config.json`` via the
``mechanisms_dir`` field:

.. code-block:: json

   {
       "components": {
           "mechanisms_dir": "/path/to/mod/files"
       }
   }

Simulation implementations (e.g. Neurodamus, BlueCelluLab) are responsible
for compiling these files (typically with ``nrnivmodl``) and loading the
resulting shared library before any cell or synapse instantiation occurs.

Synapse Models
--------------

Each chemical synapse is a point process created by a synapse helper, a HOC
template that also sets the parameters of the mechanism from the edge
attributes (see :doc:`synapse_helpers`). The model of a synapse is chosen by,
in order of precedence:

1. ``modoverride`` in the ``connection_overrides`` of the simulation
   configuration, for the connections it selects:

   .. code-block:: json

      "connection_overrides": [
         {
             "name": "plasticity",
             "source": "hex_O1Excitatory",
             "target": "hex_O1Excitatory",
             "modoverride": "GluSynapse",
             "weight": 1.0
         }
     ]

   ``"GluSynapse"`` selects the helper ``GluSynapseHelper``. All parameters
   the model needs must be in the SONATA edges file; otherwise instantiation
   fails.

2. ``model_template`` of the edge, ``hoc:<Name>`` (see
   :ref:`circuit_synapse_models`), for each synapse. A circuit uses it to ship
   its own synapse models: a MOD file and a helper HOC file
   (``<Name>Helper.hoc``) for each, in ``mechanisms_dir`` and ``models_dir``.

3. The default models of the simulator: ``ProbAMPANMDA_EMS``
   (``AMPANMDAHelper.hoc``) for excitatory synapses and ``ProbGABAAB_EMS``
   (``GABAABHelper.hoc``) for inhibitory synapses.

A circuit can also change a default model without a helper: a MOD file in
``mechanisms_dir`` with the same ``POINT_PROCESS`` name and the variables the
default helper sets, e.g. a ``ProbAMPANMDA_EMS.mod`` with other NMDA kinetics,
replaces the simulator's in the whole simulation.

Conventions and Best Practices
--------------------------------

- **Reproducible random numbers**: MOD files that use random-number generators
  (e.g. for stochastic synapses or channel noise) should expose the RNG stream
  ID as an assignable parameter so that the simulator can initialise it in a
  deterministic, per-synapse manner.
- **Global variables**: Global variables declared in MOD files (``GLOBAL``
  keyword) affect every instance of that mechanism. They can be overridden
  via HOC snippets (e.g. in ``synapse_configure``), but care must be taken
  because the change applies universally.
- **POINTER mechanisms**: Gap-junction and continuous-connection models that
  use ``POINTER`` variables require the simulator to explicitly bind the
  pointer to the target variable (usually another cell's membrane potential)
  after all cells have been instantiated.
- **Compilation order**: MOD files may depend on each other. The compilation
  tool (``nrnivmodl``) resolves most dependencies automatically, but
  ``POINTER``-based models should be checked for correct symbol resolution.

Relationship to HOC Templates
------------------------------

MOD files define the low-level biophysical mechanisms, while the
:doc:`HOC template <hoc-emodel>` defines how those mechanisms are inserted
into the cell morphology and how their parameters are mapped from the SONATA
node and edge files. For example:

- The HOC template may insert ``hh`` or custom channels into specific
  ``SectionList``\ s (``somatic``, ``axonal``, ``apic``, etc.).
- Synapse helpers (``<Name>Helper.hoc``, see :doc:`synapse_helpers`) bridge
  the edge-file parameters and the MOD file ``PARAMETER``\ s, ensuring that
  each synapse instance receives the correct reversal potential and timing
  constants. The conductance reaches the synapse as the ``NetCon`` weight.

References
----------

- `NMODL documentation <https://nrn.readthedocs.io/en/latest/nmodl/index.html>`_
- `NEURON HOC reference <https://nrn.readthedocs.io/en/latest/hoc/index.html>`_
- `SONATA extension documentation <https://sonata-extension.readthedocs.io/en/latest/sonata_overview.html>`_
- `SONATA specification (Allen Institute) <https://github.com/AllenInstitute/sonata/blob/main/docs/SONATA_DEVELOPER_GUIDE.md>`_
