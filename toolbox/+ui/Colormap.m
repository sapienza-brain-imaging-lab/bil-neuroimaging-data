classdef Colormap < mixin.serializable
	properties (Access = public, Dependent, AbortSet)
		name(1,1)			string {mustBeNonzeroLengthText}
		numColors(1,1)		double {mustBeInteger, mustBePositive}
		color(:,:)			double {mustBeReal, mustBeGreaterThanOrEqual(color,0), mustBeLessThanOrEqual(color,1)}
	end

	properties (Access = private)
		prName				= "custom"
		prNumColors			= 256
		prColor
	end

	properties (Access = private, Constant)
		names = ["parula","jet","hsv","hot","cool","spring","summer","autumn","winter","gray","bone","copper","pink","regions"]
	end

	methods (Static)
		function this = standard
			this = ui.Colormap.empty;
			names = ui.Colormap.names;
			for i=1:length(names)
				this(i) = ui.Colormap(names(i));
			end
		end
	end

	methods
		function this = Colormap (name, color)
			narginchk(0,2);
			switch nargin
				case 0
					this.name = "gray";
				case 1
					if isempty(name)
						this(:) = [];
					elseif isnumeric(name)
						this.prNumColors = size(name,1);
						this.color = name;
					else
						name = validateNames(name);
						this.name = name(1);
						for i=2:length(name)
							this(i) = ui.Colormap(name(i)); %#ok<AGROW>
						end
					end
				case 2
					this.name		= name;
					this.numColors	= color;
			end
		end

		function l = get.numColors (this)
			l = this.prNumColors;
		end

		function this = set.numColors (this, numColors)
			if numColors ~= this.prNumColors
				if this.prName == "custom"
					if this.prNumColors < numColors
						this.prColor(this.prNumColors+1:numColors,:) = this.prColor(end,:);
					else
						this.prColor(this.prNumColors+1:numColors,:) = [];
					end
					this.prNumColors = numColors;
				else
					this.prNumColors = numColors;
					this = setDefaultColormap(this);
				end
			end
		end

		function name = get.name (this)
			name = this.prName;
		end

		function this = set.name (this, n)
			mustBeMember(n, this.names);
			this.prName = n;
			this = setDefaultColormap(this);
		end

		function v = get.color (this)
			v = this.prColor;
		end

		function this = set.color (this, color)
			assert(size(color,1) == this.prNumColors, 'Colors in the color map should be %d, not %d.', this.prNumColors, size(color,1));
			assert(any(size(color,2) == [3,4]), 'Colors must have three or four elements.');
			if size(color,2) == 3
				color(:,4) = 1;
			end
			this.prColor = color;
			this.prName  = "custom";
		end

		function apply (this, fig)
			arguments
				this(1,1)		ui.Colormap
				fig(1,1)		matlab.ui.Figure = gcf
			end

			set(fig, 'ColorMap', this.prColor(:,1:3));
		end
	end

	methods (Access = protected)
		function p = getSerializableProperties (this, mode)
			p = getSerializableProperties@mixin.serializable(this, mode);
			if this.prName ~= "custom"
				p(p == "color") = [];
			end
		end

		function this = encodeObject (this, encoder)
			addChild(encoder, "name", this.prName);
			addChild(encoder, "numColors", this.numColors);
			if this.prName == "custom"
				addChild(encoder, "color", this.prColor);
			end
		end

		function this = decodeObject (this, decoder)
			this.prName = decoder.Properties.name;
			this.prNumColors = decoder.Properties.numColors;
			if this.prName == "custom"
				this.prColor = decoder.Properties.color;
			end
		end
	end

	properties (Access = private, Constant)
		optionalProperties = "color"
	end

	methods (Access = private)
		function this = setDefaultColormap (this)
			switch this.prName
				case "autumn"
					this.prColor = autumn(this.prNumColors);
				case "bone"
					this.prColor = bone(this.prNumColors);
				case "cool"
					this.prColor = cool(this.prNumColors);
				case "copper"
					this.prColor = copper(this.prNumColors);
				case "gray"
					this.prColor = gray(this.prNumColors);
				case "hot"
					this.prColor = hot(this.prNumColors + round(this.prNumColors/5));
					this.prColor = this.prColor(end-this.prNumColors+1:end,:);
				case "hsv"
					this.prColor = hsv(this.prNumColors);
				case "jet"
					this.prColor = jet(this.prNumColors);
				case "lines"
					this.prColor = lines(this.prNumColors);
				case "parula"
					this.prColor = parula(this.prNumColors);
				case "pink"
					this.prColor = pink(this.prNumColors);
				case "regions"
					this.prColor = regionsColorMap(this.prNumColors);
				case "spring"
					this.prColor = spring(this.prNumColors);
				case "summer"
					this.prColor = summer(this.prNumColors);
				case "winter"
					this.prColor = winter(this.prNumColors);
			end
			this.prColor(:,4) = 1;
		end
	end
end

function str = validateNames (str)
	arguments
		str(1,:)	string {mustBeNonzeroLengthText}
	end
end

function rgb = regionsColorMap (n)
	rgb = [...
		0    1.0000    1.0000
		0.4375    1.0000    0.6250
		0         0    1.0000
		1.0000    0.9375         0
		0    0.8125    1.0000
		0.0625    1.0000    1.0000
		1.0000    0.1250         0
		0    0.4375    1.0000
		1.0000    0.4375         0
		1.0000    0.3750         0
		0.1875    1.0000    0.8750
		0.3750    1.0000    0.6875
		0.9375    1.0000    0.1250
		0.1250    1.0000    0.9375
		0         0    0.6250
		0.3125    1.0000    0.7500
		1.0000    0.2500         0
		1.0000    0.5000         0
		0    0.8750    1.0000
		1.0000         0         0
		1.0000    0.8125         0
		0    0.5000    1.0000
		0    0.6875    1.0000
		0.7500    1.0000    0.3125
		1.0000    0.5625         0
		0    0.1250    1.0000
		0.5625    1.0000    0.5000
		0         0    0.9375
		0.6875    1.0000    0.3750
		0         0    0.7500
		0.7500         0         0
		1.0000    0.6875         0
		0.8750    1.0000    0.1875
		1.0000    0.1875         0
		0.8125         0         0
		0.2500    1.0000    0.8125
		0         0    0.6875
		0    0.1875    1.0000
		0.5625         0         0
		1.0000    1.0000    0.0625
		1.0000    0.8750         0
		1.0000    0.3125         0
		1.0000    0.0625         0
		1.0000    0.6250         0
		0    0.3750    1.0000
		0.5000    1.0000    0.5625
		0         0    0.8750
		0    0.2500    1.0000
		0    0.9375    1.0000
		0    0.0625    1.0000
		0.6250         0         0
		1.0000    0.7500         0
		1.0000    1.0000         0
		0.8125    1.0000    0.2500
		0.8750         0         0
		0.9375         0         0
		0         0    0.8125
		0    0.7500    1.0000
		0.6875         0         0
		0    0.6250    1.0000
		0    0.3125    1.0000
		0.6250    1.0000    0.4375
		0    0.5625    1.0000
		0         0    0.5625];
	rgb = repmat(rgb, ceil(n / size(rgb,1)), 1);
	rgb = rgb(1:n,:);
end
