# PCB thermal design

Final project for Thermal Cooling and Management of Electronic Components, Technion (April 2026), by Gabriel Berezovsky and [Daniel Roth](https://www.linkedin.com/in/daniel-roth-8a4a13288/).

We analysed two cooling configurations for a communications PCB dissipating 30.4 W: forced convection with heat sinks and a sealed aluminium enclosure exposed to solar radiation. We combined analytical thermal-resistance models, CAD, parametric studies and ANSYS Icepak simulations.

The sealed design initially exceeded the U2 microcontroller's allowable case temperature. Adding a second heat spreader reduced its maximum simulated temperature from 100.13°C to 62.92°C, bringing all modelled components within their case-temperature limits.

## Project files

- [Final report (PDF)](Report.pdf): full analytical and numerical study, with student ID numbers removed.
- [SolidWorks and STEP files](Solidworks/): native assembly, drawings, component parts and neutral-format geometry exports.
- [Configuration A](ConfigurationA/): MATLAB analysis and Icepak project for the air-cooled design.
- [Configuration B](ConfigurationB/): Python geometry optimiser and Icepak projects for the sealed design, with and without the second spreader.

## Reproducing the analysis

Open the native CAD files with SolidWorks or the STEP files in a compatible CAD application. Open the AEDT projects in ANSYS Electronics Desktop with Icepak. Run the MATLAB script in MATLAB and the Python script using Python 3. Solver caches are not included; rerun the simulations to regenerate results. The report documents material and boundary-condition assumptions.

The findings are from analytical models and steady-state simulations, not physical prototype testing. The original source files have been preserved except for removing a workstation-specific export path from the Configuration A project.
