#include "Vfsm_seq_detector.h"
#include "verilated.h"
#include "verilated_vcd_c.h"

#include <cstdint>
#include <iostream>
#include <vector>

namespace {

constexpr vluint64_t HALF_PERIOD_NS = 10; // 50 MHz -> periodo de 20 ns (10 ns por semi-ciclo)

struct SimContext {
    Vfsm_seq_detector dut;
    VerilatedVcdC* tfp = nullptr;
    vluint64_t time_ns = 0;

    explicit SimContext(bool trace_enabled) {
        dut.clk = 0;
        dut.rst_n = 0;
        dut.in_bit = 0;
        dut.eval();

        if (trace_enabled) {
            Verilated::traceEverOn(true);
            tfp = new VerilatedVcdC;
            dut.trace(tfp, 99);
            tfp->open("fsm_verilator.vcd");
        }
    }

    ~SimContext() {
        if (tfp != nullptr) {
            tfp->close();
            delete tfp;
        }
        dut.final();
    }

    void step_half_cycle() {
        dut.clk = dut.clk ? 0 : 1;
        dut.eval();
        if (tfp != nullptr) {
            tfp->dump(time_ns);
        }
        time_ns += HALF_PERIOD_NS;
    }

    void tick_cycle() {
        step_half_cycle(); // Flanco de subida (posedge clk)
        step_half_cycle(); // Flanco de bajada (negedge clk)
    }

    void send_bit(uint8_t bit_val) {
        dut.in_bit = bit_val ? 1 : 0;
        dut.eval(); // Evaluar salida Mealy combinacional inmediata ante cambio de entrada
        std::cout << "[" << time_ns << " ns] rst_n=" << static_cast<int>(dut.rst_n)
                  << " | in_bit=" << static_cast<int>(dut.in_bit)
                  << " | seq_found=" << static_cast<int>(dut.seq_found) << '\n';
        tick_cycle();
    }
};

} // namespace

int main(int argc, char** argv) {
    Verilated::commandArgs(argc, argv);

    SimContext sim(/*trace_enabled=*/true);

    // 1. Mantener reset activo durante 2 ciclos completos (40 ns)
    for (int i = 0; i < 2; ++i) {
        sim.dut.rst_n = 0;
        sim.tick_cycle();
    }

    // 2. Liberar reset
    sim.dut.rst_n = 1;
    sim.dut.eval();
    std::cout << "[" << sim.time_ns << " ns] --- Reset liberado ---\n";

    // 3. Secuencia de prueba: 1, 0, 1 (match), 0, 1 (match solapado), 0, 0, 1
    const std::vector<uint8_t> bits = {1, 0, 1, 0, 1, 0, 0, 1};
    for (uint8_t b : bits) {
        sim.send_bit(b);
    }

    // 4. Ciclos adicionales de drenaje
    for (int i = 0; i < 2; ++i) {
        sim.send_bit(0);
    }

    std::cout << "[" << sim.time_ns << " ns] --- Fin de simulacion ---\n";
    return 0;
}
