classdef (HandleCompatible) Label < mixin.comparable
	properties (Access = public)
		name(1,1)		string
		key(1,1)		double {mustBeInteger, mustBeNonnegative} = 0
		color(1,4)		double = [1 1 1 1]
		active(1,1)		logical = false
	end

	methods
		function this = Label (key, name, color)
			if nargin == 1 && isa(key, 'ni.types.Label')
				this = key;
			elseif nargin > 1
				if isempty(key)
					this(:) = [];
					return
				end
				active = num2cell(key > 0);
				key = num2cell(key);
				name = cellstr(name);
				[this(1:numel(key)).key] = key{:};
				[this.name] = name{:};
				[this.active] = active{:};
				if nargin > 2
					if isnumeric(color) && size(color,2) == 4
						tmp = color;
						color = validatecolor(color(:,1:3), 'multiple');
						color(:,4) = tmp(:,4);
						color = num2cell(color, 2);
					else
						color = num2cell(validatecolor(color, 'multiple'));
					end						
				else
					color = num2cell(ni.render.options.defaultLabelColors(length(this)));
				end
				[this.color] = color{:};
			elseif nargin
				error('Invalid Label construction.');
			end
		end
		
		function T = table (this)
			T = table([this.name]', [this.key]', cat(1, this.color), [this.active]', 'VariableNames', ["Name","Key","Color","Active"]);
		end

		function disp (this)
			disp(table(this));
		end
	end
	
	methods (Access = public, Static)
		function this = load (fileName)
			arguments
				fileName(1,1)		string {mustBeFile}
			end
		
			if endsWith(fileName, ".tsv")
				val = readtsv(fileName);
				assert(all(ismember(["index","name"], val.Properties.VariableNames)));
				if any(val.Properties.VariableNames == "color")
					this = ni.types.Label(val.index, val.name, val.color);
				else
					this = ni.types.Label(val.index, val.name);
				end
			elseif endsWith(fileName, ".txt")
				fid = fopen(fileName, 'rt');
				val = textscan(fid, '%d %[^\n]');
				fclose(fid);
				if ~isempty(val{1}) && ~all(val{1} == 0)
					color = ni.render.options.defaultLabelColors(length(val{1}));
					this = ni.types.Label(val{1}, val{2}, color);
				end
			else
				error("Don't know how to read labels from file '%s'.", fileName);
			end
			this([this.key] == 0) = [];
		end
		
		function this = decode (xmlNode)
			xmlNode = getChildren(xmlNode, "LabelTable", "scalarOrEmpty");
			xmlNode = getChildren(xmlNode, "Label");
			key		= getAttribute(xmlNode, "Key", DataType="number");
			red		= getAttribute(xmlNode, "Red", DataType="number");
			green	= getAttribute(xmlNode, "Green", DataType="number");
			blue	= getAttribute(xmlNode, "Blue", DataType="number");
			alpha	= getAttribute(xmlNode, "Alpha", DataType="number", DefaultValue=1);
			color	= [red, green, blue, alpha];
			this	= ni.types.Label(key, getTextValue(xmlNode), color);
		end
	end
	
	methods (Access = public)
		function [name, value] = encode (this)
			name = "LabelTable";
			if isempty(this)
				value = [];
			else
				value = struct( ...
					'Key_XmlAttribute',			{this.key}, ...
					'Red_XmlAttribute',			arrayfun(@(x)x.color(1), this, 'UniformOutput', false), ...
					'Green_XmlAttribute',		arrayfun(@(x)x.color(2), this, 'UniformOutput', false), ...
					'Blue_XmlAttribute',		arrayfun(@(x)x.color(3), this, 'UniformOutput', false), ...
					'Alpha_XmlAttribute',		arrayfun(@(x)x.color(4), this, 'UniformOutput', false), ...
					'Value_XmlTextContent',		{this.name});
				value = struct( ...
					'Label',		value);
			end
		end
		
		function save (this, fileName)
			arguments
				this(1,:)		ni.types.Label
				fileName(1,1)	string {mustBeNonzeroLengthText}
			end
			
			this([this.key] == 0) = [];
			if endsWith(fileName, ".tsv")
				T = table([this.key]', [this.name]', cat(1, this.color), 'VariableNames', ["index","name","color"]);
				writetsv(T, fileName);
			elseif endsWith(fileName, ".txt")
				fid = fopen(fileName, 'wt');
				str = [{this.key}; {this.name}];
				fprintf(fid, '%d\t%s\n', str{:});
				fclose(fid);
			else
				error("Don't know how to read labels from file '%s'.", fileName);
			end
		end
	end
	
	methods (Access = protected)
		function eq = compareObjects (this, that)
			eq = [this.key] == [that.key] ...
				& [this.name] == [that.name];
		end
		
		function [b,c] = uniqueObjects (this, varargin)
			[~,b,c] = unique([this.key], varargin{:});
		end
	end
end