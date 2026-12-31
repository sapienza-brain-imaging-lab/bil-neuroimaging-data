classdef Series < ni.types.dimensions.Dimension
	properties (Access = public)
		start(1,1)		double = 0
		step(1,1)		double = 1
		numPoints(1,1)	double {mustBeInteger, mustBePositive} = 1
		exponent(1,1)	double {mustBeInteger, mustBeNonnegative} = 0
		unit(1,1)		ni.types.dimensions.SeriesUnit = ni.types.dimensions.SeriesUnit.Seconds
	end
	
	methods
		function this = Series (numPoints)
			this.type = ni.types.dimensions.DimensionType.Series;
			if nargin
				this.numPoints = numPoints;
			end
		end
	end
	
	methods (Access = protected)
		function dim = computeDim (this)
			dim = this.numPoints;
		end
		
		function name = onGetName (this)
			name = string((0:(this.numPoints-1))*this.step);
		end
		
		function this = onDecode (this, xml)
			this.exponent = getAttribute(xml, "SeriesExponent", DataType="number");
			this.start = getAttribute(xml, "SeriesStart", DataType="number") * 10^this.exponent;
			this.step = getAttribute(xml, "SeriesStep", DataType="number") * 10^this.exponent;
			this.numPoints = getAttribute(xml, "NumberOfSeriesPoints", DataType="number");
			switch getAttribute(xml, "SeriesUnit", DataType="string")
				case "SECOND"
					this.unit = ni.types.dimensions.SeriesUnit.Seconds;
				case "HERTZ"
					this.unit = ni.types.dimensions.SeriesUnit.Hertz;
				case "METER"
					this.unit = ni.types.dimensions.SeriesUnit.Meters;
				case "RADIAN"
					this.unit = ni.types.dimensions.SeriesUnit.Radians;
			end
		end
		
		function val = onEncode (this)
			val.IndicesMapToDataType_XmlAttribute = "CIFTI_INDEX_TYPE_SERIES";
			val.SeriesStart_XmlAttribute = this.start / 10^this.exponent;
			val.SeriesStep_XmlAttribute = this.step / 10^this.exponent;
			val.NumberOfSeriesPoints_XmlAttribute = this.numPoints;
			val.SeriesExponent_XmlAttribute = this.exponent;
			switch this.unit
				case ni.types.dimensions.SeriesUnit.Seconds
					val.SeriesUnit_XmlAttribute = "SECOND";
				case ni.types.dimensions.SeriesUnit.Hertz
					val.SeriesUnit_XmlAttribute = "HERTZ";
				case ni.types.dimensions.SeriesUnit.Meters
					val.SeriesUnit_XmlAttribute = "METER";
				case ni.types.dimensions.SeriesUnit.Radians
					val.SeriesUnit_XmlAttribute = "RADIAN";
			end
		end
	end
end
