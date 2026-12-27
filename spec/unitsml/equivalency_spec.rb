# frozen_string_literal: true

require "spec_helper"

RSpec.describe Unitsml::Equivalency do
  def converted(value, unit, target, equivalence)
    quantity = Unitsml::Quantity.new(value: value, unit: unit)
    quantity.convert_to(target, equivalence: equivalence)
  end

  def speed_of_light
    described_class::SPEED_OF_LIGHT
  end

  def planck
    described_class::PLANCK_CONSTANT
  end

  def boltzmann
    described_class::BOLTZMANN_CONSTANT
  end

  describe ":spectral" do
    it "converts wavelength to frequency (500 nm = 599.584916 THz)" do
      expect(converted(500, "nm", "THz", :spectral).value)
        .to eq(Rational(149_896_229, 250_000))
    end

    it "converts wavelength to photon energy (E = hc / lambda)" do
      expect(converted(500, "nm", "J", :spectral).value)
        .to eq((planck * speed_of_light) / Rational(5, 10**7))
    end

    it "converts wavelength to wavenumber (500 nm = 20000 cm^-1)" do
      expect(converted(500, "nm", "cm^-1", :spectral).value).to eq(20_000)
    end

    it "converts energy to wavenumber (1 J = 1 / (100 hc) cm^-1)" do
      expected = 1 / (100 * planck * speed_of_light)

      expect(converted(1, "J", "cm^-1", :spectral).value).to eq(expected)
    end

    it "converts wavenumber to frequency (1 cm^-1 = 29.9792458 GHz)" do
      expect(converted(1, "cm^-1", "GHz", :spectral).value)
        .to eq(Rational(149_896_229, 5_000_000))
    end

    it "converts frequency to energy (1 GHz = h * 10^9 J)" do
      expect(converted(1, "GHz", "J", :spectral).value).to eq(planck * (10**9))
    end

    it "carries the target unit and the exact rational value" do
      result = converted(1, "THz", "J", :spectral)

      expect(result.value).to be_a(Rational)
      expect(result.norm_text).to eq("J")
    end
  end

  describe ":mass_energy" do
    it "converts mass to energy (1 kg = c^2 J)" do
      expect(converted(1, "kg", "J", :mass_energy).value)
        .to eq(speed_of_light**2)
    end

    it "converts energy back to mass (1 J = 1 / c^2 kg)" do
      expect(converted(1, "J", "kg", :mass_energy).value)
        .to eq(1 / (speed_of_light**2))
    end
  end

  describe ":temperature_energy" do
    it "converts thermodynamic temperature to energy (1 K = k_B J)" do
      expect(converted(1, "K", "J", :temperature_energy).value).to eq(boltzmann)
    end

    it "reaches kelvin through the affine offset (20 degC is 293.15 K)" do
      celsius = converted(20, "degC", "J", :temperature_energy).value
      kelvin = converted(Rational(29_315, 100), "K", "J", :temperature_energy)

      expect(celsius).to eq(kelvin.value)
    end

    it "converts energy back to thermodynamic temperature" do
      expect(converted(1, "J", "K", :temperature_energy).value)
        .to eq(1 / boltzmann)
    end
  end

  describe "gates" do
    it "ignores the equivalence when the dimensions already match" do
      expect(converted(500, "nm", "nm", :spectral).value).to eq(500)
      expect(converted(1, "km", "m", :mass_energy).value).to eq(1000)
    end

    it "refuses mass and energy under :spectral" do
      expect { converted(1, "kg", "J", :spectral) }
        .to raise_error(
          Unitsml::Errors::ConversionError,
          /spectral equivalence does not relate mass and energy/,
        )
    end

    it "refuses mass and temperature under :mass_energy" do
      expect { converted(1, "kg", "K", :mass_energy) }
        .to raise_error(
          Unitsml::Errors::ConversionError,
          /mass_energy equivalence does not relate mass and temperature/,
        )
    end

    it "refuses a dimension it cannot classify" do
      # eV is a root unit without canonical data in unitsdb today.
      expect { converted(20, "degC", "eV", :temperature_energy) }
        .to raise_error(
          Unitsml::Errors::ConversionError,
          /cannot classify the dimensions/,
        )
    end

    it "refuses an unknown equivalence" do
      expect { converted(1, "m", "s", :thermal) }
        .to raise_error(
          Unitsml::Errors::ConversionError,
          /unknown equivalence :thermal/,
        )
    end

    it "refuses a difference quantity" do
      hot = Unitsml::Quantity.new(value: 25, unit: "degC")
      difference = hot - Unitsml::Quantity.new(value: 20, unit: "degC")

      expect { difference.convert_to("J", equivalence: :temperature_energy) }
        .to raise_error(Unitsml::Errors::ConversionError, /not differences/)
    end
  end
end
