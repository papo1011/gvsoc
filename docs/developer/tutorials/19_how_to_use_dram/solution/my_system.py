import gvsoc.systree
import gvsoc.runner

import cpu.iss.riscv
import memory.memory
import memory.dramsys
import vp.clock_domain
import interco.router
import utils.loader.loader
import gdbserver.gdbserver


GAPY_TARGET = True


class Soc(gvsoc.systree.Component):

    def __init__(self, parent, name, parser):
        super().__init__(parent, name)

        [args, __] = parser.parse_known_args()

        # Keep the application, its stack and the runtime in local memory.
        mem = memory.memory.Memory(self, 'mem', size=0x00100000)

        ico = interco.router.Router(self, 'ico')
        ico.o_MAP(mem.i_INPUT(), 'mem', base=0x00000000, size=0x00100000, rm_base=True)

        # Expose a 1 MiB window of the default HBM2 channel.
        dram = memory.dramsys.Dramsys(self, 'dram')
        dram.add_properties({'dram-type': 'hbm2'})
        ico.o_MAP(gvsoc.systree.SlaveItf(dram, 'input', signature='io'),
            'dram', base=0x80000000, size=0x00100000, rm_base=True)

        host = cpu.iss.riscv.Riscv(self, 'host', isa='rv64imafdc')
        host.o_FETCH     (ico.i_INPUT    ())
        host.o_DATA      (ico.i_INPUT    ())
        host.o_DATA_DEBUG(ico.i_INPUT    ())

        loader = utils.loader.loader.ElfLoader(self, 'loader', binary=args.binary)
        loader.o_OUT     (ico.i_INPUT    ())
        loader.o_START   (host.i_FETCHEN ())
        loader.o_ENTRY   (host.i_ENTRY   ())

        gdbserver.gdbserver.Gdbserver(self, 'gdbserver')


class Rv64(gvsoc.systree.Component):

    def __init__(self, parent, name, parser, options):
        super().__init__(parent, name, options=options)

        clock = vp.clock_domain.Clock_domain(self, 'clock', frequency=100000000)
        soc = Soc(self, 'soc', parser)
        clock.o_CLOCK(soc.i_CLOCK())


class Target(gvsoc.runner.Target):

    def __init__(self, parser, options):
        super().__init__(parser, options,
            model=Rv64, description="RV64 virtual board with DRAMSys")
