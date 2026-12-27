# frozen_string_literal: true

module Unitsml
  # Cross-dimension conversions through named physical relations
  # (unitsml-ruby#182): wavelength <-> frequency <-> photon energy <->
  # wavenumber (:spectral), mass <-> energy (:mass_energy), thermodynamic
  # temperature <-> energy (:temperature_energy).
  #
  # The constants are exact SI defining constants (2019 SI): the numerical
  # values of c, h and k_B are fixed, so the relations stay exact in
  # Rational arithmetic.
  module Equivalency
    NAMES = %i[spectral mass_energy temperature_energy].freeze

    SPEED_OF_LIGHT = Rational(299_792_458)            # m s^-1
    PLANCK_CONSTANT = Rational(662_607_015, 10**42)   # J s (6.62607015e-34)
    BOLTZMANN_CONSTANT = Rational(1_380_649, 10**29)  # J K^-1 (1.380649e-23)

    # The dimension vectors (as Quantity#dimension_vector reports them) the
    # equivalencies classify.
    DIMENSIONS = {
      length: { "Length" => 1 }.freeze,
      frequency: { "Time" => -1 }.freeze,
      energy: { "Length" => 2, "Mass" => 1, "Time" => -2 }.freeze,
      wavenumber: { "Length" => -1 }.freeze,
      mass: { "Mass" => 1 }.freeze,
      temperature: { "ThermodynamicTemperature" => 1 }.freeze,
    }.freeze

    # Each relation takes the source value in the source's canonical SI
    # unit (metre, hertz, joule, reciprocal metre, kilogram, kelvin) and
    # returns the target value in the target's canonical SI unit.
    RELATIONS = {
      spectral: {
        %i[length frequency] => ->(x) { SPEED_OF_LIGHT / x },
        %i[length energy] => ->(x) { (PLANCK_CONSTANT * SPEED_OF_LIGHT) / x },
        %i[length wavenumber] => ->(x) { 1 / x },
        %i[frequency length] => ->(x) { SPEED_OF_LIGHT / x },
        %i[frequency energy] => ->(x) { PLANCK_CONSTANT * x },
        %i[frequency wavenumber] => ->(x) { x / SPEED_OF_LIGHT },
        %i[energy length] => ->(x) { (PLANCK_CONSTANT * SPEED_OF_LIGHT) / x },
        %i[energy frequency] => ->(x) { x / PLANCK_CONSTANT },
        %i[energy wavenumber] => lambda { |x|
          x / (PLANCK_CONSTANT * SPEED_OF_LIGHT)
        },
        %i[wavenumber length] => ->(x) { 1 / x },
        %i[wavenumber frequency] => ->(x) { SPEED_OF_LIGHT * x },
        %i[wavenumber energy] => lambda { |x|
          PLANCK_CONSTANT * SPEED_OF_LIGHT * x
        },
      }.freeze,
      mass_energy: {
        %i[mass energy] => ->(x) { x * (SPEED_OF_LIGHT**2) },
        %i[energy mass] => ->(x) { x / (SPEED_OF_LIGHT**2) },
      }.freeze,
      temperature_energy: {
        %i[temperature energy] => ->(x) { BOLTZMANN_CONSTANT * x },
        %i[energy temperature] => ->(x) { x / BOLTZMANN_CONSTANT },
      }.freeze,
    }.freeze

    class << self
      def resolve(equivalence)
        name = equivalence.to_sym
        return name if NAMES.include?(name)

        raise Errors::ConversionError,
              "unknown equivalence #{equivalence.inspect}; known: " \
              "#{NAMES.join(', ')}"
      end

      def classify(vector)
        return if vector.nil?

        DIMENSIONS.key(vector)
      end

      def relation(name, source_class, target_class)
        RELATIONS.fetch(name)[[source_class, target_class]] or
          raise Errors::ConversionError,
                "#{name} equivalence does not relate " \
                "#{source_class || 'this dimension'} and " \
                "#{target_class || 'that dimension'}"
      end
    end
  end
end
