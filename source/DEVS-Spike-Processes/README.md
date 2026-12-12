# DEVS-Spike-Processes (spike D0, throw-away code)

Controlled Pharo processes under a simulated clock, with Zinc/WebSocket/UDP running unchanged
over simulated sockets. Not meant to be merged; see the spike report.

Try it (in an image with DEVS-Models loaded; this installs global hooks that are inert outside a component):

    SimWorld new installHooks.
    res := SimScenario ping: [:w :r :s :c | ].   "{result. world}"
    res last trace. res last shutdown.
    SimWorld new uninstallHooks.  "then remove the Time/Socket class extensions"
